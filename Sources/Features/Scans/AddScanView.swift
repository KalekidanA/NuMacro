// Sources/Features/Scans/AddScanView.swift — pick a body scan report (PDF, photo, camera or typed) and read it on the phone.
//
// 1. Objective: import a body composition report into a checked draft with as little typing as possible.
// 2. Most important: the four ways to add a report, then the values found for confirmation.
// 3. Primary action: choosing a source; typing the numbers is always offered.
// 4. Removed: sharing or uploading anything, lab reports, and reading without confirmation.
// 5. Feedback: a spinner and "Reading your report on this phone" while reading, then the confirm screen.
import AVFoundation
import NuMacroKit
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct AddScanView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var onSaved: (() -> Void)?

    @State private var pendingDraft: ScanDraft?
    @State private var reading = false
    @State private var readTask: Task<Void, Never>?
    @State private var note: String?
    @State private var showingPDFImporter = false
    @State private var photoItem: PhotosPickerItem?
    @State private var showingCamera = false
    @State private var showsCameraRow = false

    private var units: UnitSystem { model.profile?.unitSystem ?? .regionDefault() }

    var body: some View {
        NavigationStack {
            Group {
                if reading {
                    readingView
                } else if let pendingDraft {
                    ConfirmScanView(draft: pendingDraft, units: units) {
                        onSaved?()
                        dismiss()
                    }
                } else {
                    pickerView
                }
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(Text(verbatim: navigationTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
        }
        .task {
            showsCameraRow = DocumentCameraView.showsCameraRow
        }
        .fileImporter(isPresented: $showingPDFImporter, allowedContentTypes: [.pdf]) { result in
            handlePDFResult(result)
        }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            readPhoto(item)
        }
        .onDisappear {
            readTask?.cancel()
            readTask = nil
        }
        .fullScreenCover(isPresented: $showingCamera) {
            DocumentCameraView(
                onImages: { pages in
                    showingCamera = false
                    read(.images(pages))
                },
                onCancel: { showingCamera = false },
                onFailure: {
                    showingCamera = false
                    note = ScanText.cameraProblem
                }
            )
            .ignoresSafeArea()
        }
        .sheetStyle()
    }

    private var navigationTitle: String {
        pendingDraft == nil || reading ? ScanText.addScan : ScanText.confirmTitle
    }

    @ToolbarContentBuilder private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            if reading {
                Button(LocalizedStringKey(ScanText.cancel)) {
                    cancelReading()
                }
                .foregroundStyle(Theme.textSecondary)
            } else if pendingDraft != nil {
                Button(LocalizedStringKey(ScanText.back)) {
                    pendingDraft = nil
                    note = nil
                    photoItem = nil
                }
                .foregroundStyle(Theme.textSecondary)
            } else {
                Button(LocalizedStringKey(ScanText.cancel)) {
                    dismiss()
                }
                .foregroundStyle(Theme.textSecondary)
            }
        }
    }

    // MARK: Pick a source

    private var pickerView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    Text(verbatim: ScanText.bodyScanOnly)
                        .scaledFont(size: 17, weight: .semibold)
                        .foregroundStyle(Theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: ScanText.checkValues)
                        .scaledFont(size: 14, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let note {
                    Text(verbatim: note)
                        .scaledFont(size: 14, weight: .medium)
                        .foregroundStyle(Theme.accentText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                VStack(spacing: Theme.Spacing.m) {
                    optionRow(ScanText.choosePDF, systemImage: "doc.text") {
                        showingPDFImporter = true
                    }
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        ScanRowLabel(title: ScanText.choosePhoto, systemImage: "photo")
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(Text("Opens your photo library."))
                    if showsCameraRow {
                        optionRow(ScanText.scanWithCamera, systemImage: "camera") {
                            startCamera()
                        }
                    }
                    optionRow(ScanText.typeNumbers, systemImage: "keyboard") {
                        note = nil
                        pendingDraft = ScanDraft()
                    }
                }
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.vertical, Theme.Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var readingView: some View {
        VStack(spacing: Theme.Spacing.l) {
            ProgressView()
                .controlSize(.large)
                .tint(Theme.accent)
            Text(verbatim: ScanText.reading)
                .scaledFont(size: 16, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            SecondaryButton(title: LocalizedStringKey(ScanText.cancelReading), systemImage: "xmark") {
                cancelReading()
            }
            .accessibilityHint(Text("Stops reading and goes back to the report choices."))
        }
        .padding(Theme.Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func optionRow(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ScanRowLabel(title: title, systemImage: systemImage)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: title))
    }

    // MARK: Reading

    private func handlePDFResult(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            readPDF(url)
        case .failure:
            note = ScanText.fileProblem
        }
    }

    /// Starts one read at a time and shows the reading view. A cancelled read is discarded.
    @MainActor
    private func beginRead(_ work: @escaping @MainActor () async -> ScanDraft?) {
        readTask?.cancel()
        note = nil
        reading = true
        readTask = Task { @MainActor in
            let draft = await work()
            guard !Task.isCancelled else { return }
            pendingDraft = draft
            reading = false
            readTask = nil
        }
    }

    /// Stops the running read and returns to the report choices.
    private func cancelReading() {
        readTask?.cancel()
        readTask = nil
        photoItem = nil
        pendingDraft = nil
        note = nil
        reading = false
    }

    private func readPDF(_ url: URL) {
        beginRead {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            return await self.model.readScan(from: .pdf(url))
        }
    }

    private func readPhoto(_ item: PhotosPickerItem) {
        beginRead {
            defer { self.photoItem = nil }
            do {
                guard let data = try await item.loadTransferable(type: Data.self) else {
                    if !Task.isCancelled { self.note = ScanText.photoProblem }
                    return nil
                }
                return await self.model.readScan(from: .images([data]))
            } catch {
                if !Task.isCancelled { self.note = ScanText.photoProblem }
                return nil
            }
        }
    }

    private func read(_ source: ScanSource) {
        beginRead {
            await self.model.readScan(from: source)
        }
    }

    private func startCamera() {
        note = nil
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            showingCamera = true
        case .notDetermined:
            Task {
                let granted = await AVCaptureDevice.requestAccess(for: .video)
                if granted {
                    showingCamera = true
                } else {
                    showsCameraRow = false
                }
            }
        default:
            showsCameraRow = false
        }
    }
}

/// One row on the "Add scan" list: icon, label and chevron.
private struct ScanRowLabel: View {
    let title: String
    let systemImage: String

    var body: some View {
        HStack(spacing: Theme.Spacing.m) {
            Image(systemName: systemImage)
                .scaledFont(size: 18, weight: .semibold)
                .foregroundStyle(Theme.accentText)
                .frame(width: 28)
                .accessibilityHidden(true)
            Text(verbatim: title)
                .scaledFont(size: 16, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
            Spacer(minLength: Theme.Spacing.s)
            Image(systemName: "chevron.right")
                .scaledFont(size: 13, weight: .semibold)
                .foregroundStyle(Theme.textSecondary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, Theme.Spacing.l)
        .frame(maxWidth: .infinity, minHeight: 56)
        .cardSurface()
        .contentShape(Rectangle())
    }
}

// MARK: Previews

#Preview("Light") {
    if let model = PreviewData.model() {
        AddScanView()
            .environment(model)
            .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let model = PreviewData.model() {
        AddScanView()
            .environment(model)
            .preferredColorScheme(.dark)
    }
}
