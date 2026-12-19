// Sources/Features/Eat/BarcodeScannerView.swift — scan a food barcode with the camera, or type its number.
//
// 1. Objective: read a barcode and hand its normalised digits back to Add food.
// 2. Most important: the live camera view, with a clear way to type the number when the camera can't be used.
// 3. Primary action: point at a barcode; typing the number is always offered as a quiet alternative.
// 4. Removed: scanning other code types, multiple codes at once and photo capture.
// 5. Feedback: a haptic and a stop on the first valid code, and plain errors for a wrong number.
import AVFoundation
import NuMacroKit
import SwiftUI
import UIKit
import VisionKit

struct BarcodeScannerView: View {
    let onCode: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var camera: CameraState = .checking
    @State private var showsManualEntry = false
    @State private var manualCode = ""
    @State private var manualError: String?
    @FocusState private var manualFocused: Bool

    private enum CameraState: Equatable {
        case checking, ready, unavailable
    }

    var body: some View {
        ZStack {
            Theme.scannerBackground.ignoresSafeArea()
            cameraLayer
            if showsManualEntry {
                manualOverlay
            } else {
                controls
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { manualFocused = false }
                    .scaledFont(size: 15, weight: .semibold)
            }
        }
        .onChange(of: showsManualEntry) { _, shown in
            manualFocused = shown
        }
        .task {
            await prepareCamera()
        }
    }

    // MARK: Camera

    @ViewBuilder private var cameraLayer: some View {
        switch camera {
        case .checking:
            VStack(spacing: Theme.Spacing.m) {
                ProgressView()
                    .tint(Theme.heroText)
                Text("Opening the camera...")
                    .scaledFont(size: 15, weight: .medium)
                    .foregroundStyle(Theme.scannerTextSecondary)
            }
            .accessibilityElement(children: .combine)
        case .ready:
            BarcodeScannerRepresentable { raw in
                scannerFound(raw)
            }
            .ignoresSafeArea()
        case .unavailable:
            VStack(spacing: Theme.Spacing.s) {
                Image(systemName: "camera")
                    .scaledFont(size: 28, weight: .semibold)
                    .foregroundStyle(Theme.scannerTextMuted)
                    .accessibilityHidden(true)
                Text("The camera isn't available. Type the number instead.")
                    .scaledFont(size: 15, weight: .medium)
                    .foregroundStyle(Theme.scannerTextSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(Theme.Spacing.xl)
        }
    }

    private var controls: some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .scaledFont(size: 16, weight: .bold)
                        .foregroundStyle(Theme.heroText)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Theme.scannerChrome))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Close scanner"))
                Spacer(minLength: Theme.Spacing.s)
                if camera == .ready {
                    Text("Point the camera at a barcode")
                        .scaledFont(size: 15, weight: .semibold)
                        .foregroundStyle(Theme.heroText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .padding(.horizontal, Theme.Spacing.l)
                        .frame(minHeight: 40)
                        .background(Capsule().fill(Theme.scannerChrome))
                }
                Spacer(minLength: Theme.Spacing.s)
                Color.clear
                    .frame(width: 44, height: 44)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Theme.Spacing.l)
            Spacer()
            Button {
                manualError = nil
                showsManualEntry = true
                manualFocused = true
            } label: {
                HStack(spacing: Theme.Spacing.s) {
                    Image(systemName: "keyboard")
                    .accessibilityHidden(true)
                    Text("Type the number")
                }
                .scaledFont(size: 16, weight: .semibold)
                .foregroundStyle(Theme.heroText)
                .padding(.horizontal, Theme.Spacing.xl)
                .frame(minHeight: 52)
                .background(Capsule().fill(Theme.scannerChromeStrong))
                .overlay(Capsule().stroke(Theme.glassBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("Opens a field to type the barcode digits."))
            .padding(.bottom, Theme.Spacing.xxl)
        }
        .padding(.top, Theme.Spacing.s)
    }

    // MARK: Manual entry

    private var manualOverlay: some View {
        ZStack {
            Theme.scannerScrim.ignoresSafeArea()
            GeometryReader { proxy in
                ScrollView {
                    manualCard
                        .padding(.horizontal, Theme.Spacing.xl)
                        .padding(.vertical, Theme.Spacing.xl)
                        .frame(minHeight: proxy.size.height, alignment: .center)
                }
                .scrollDismissesKeyboard(.interactively)
                .scrollBounceBehavior(.basedOnSize)
            }
        }
    }

    private var manualCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.l) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text("Type the number")
                    .font(Fonts.display(size: 28, relativeTo: .title))
                    .textCase(.uppercase)
                    .foregroundStyle(Theme.textPrimary)
                Text("The digits under the barcode.")
                    .scaledFont(size: 14, weight: .regular)
                    .foregroundStyle(Theme.textSecondary)
            }
            TextField("For example 012000161155", text: $manualCode)
                .keyboardType(.numberPad)
                .scaledFont(size: 18, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
                .focused($manualFocused)
                .onAppear { manualFocused = true }
                .padding(.horizontal, Theme.Spacing.l)
                .frame(minHeight: 52)
                .background(
                    RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                        .fill(Theme.background)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                        .stroke(Theme.surfaceBorder, lineWidth: 1)
                )
                .accessibilityLabel(Text("Barcode number"))
            if let manualError {
                Text(verbatim: manualError)
                    .scaledFont(size: 14, weight: .medium)
                    .foregroundStyle(Theme.accentText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: Theme.Spacing.m) {
                Button("Cancel") {
                    manualFocused = false
                    showsManualEntry = false
                    manualCode = ""
                    manualError = nil
                }
                .scaledFont(size: 15, weight: .semibold)
                .foregroundStyle(Theme.textSecondary)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(
                    RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                        .fill(Theme.background)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                        .stroke(Theme.surfaceBorder, lineWidth: 1)
                )
                .buttonStyle(.plain)
                Button("Look up") {
                    submitManual()
                }
                .scaledFont(size: 15, weight: .bold)
                .foregroundStyle(Theme.onAccent)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(
                    RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                        .fill(Theme.accent)
                )
                .buttonStyle(.plain)
            }
        }
        .padding(Theme.Spacing.xl)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.sheet, style: .continuous)
                .fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.sheet, style: .continuous)
                .stroke(Theme.surfaceBorder, lineWidth: 1)
        )
    }

    // MARK: Actions

    @MainActor
    private func prepareCamera() async {
        guard DataScannerViewController.isSupported else {
            camera = .unavailable
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            camera = DataScannerViewController.isAvailable ? .ready : .unavailable
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            camera = granted && DataScannerViewController.isAvailable ? .ready : .unavailable
        default:
            camera = .unavailable
        }
    }

    private func submitManual() {
        guard let code = Barcode.normalized(manualCode) else {
            manualError = String(localized: "That number doesn't look right. Check the digits.")
            return
        }
        manualFocused = false
        accept(code)
    }

    private func scannerFound(_ raw: String) {
        guard let code = Barcode.normalized(raw) else { return }
        accept(code)
    }

    private func accept(_ code: String) {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        onCode(code)
    }
}

// MARK: - VisionKit scanner

private struct BarcodeScannerRepresentable: UIViewControllerRepresentable {
    let onRawCode: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onRawCode: onRawCode)
    }

    func makeUIViewController(context: Context) -> ScannerHostController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8, .upce])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isPinchToZoomEnabled: true,
            isGuidanceEnabled: false,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        let host = ScannerHostController()
        host.scanner = scanner
        return host
    }

    func updateUIViewController(_ uiViewController: ScannerHostController, context: Context) {}

    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        private let onRawCode: (String) -> Void
        private var handled = false

        init(onRawCode: @escaping (String) -> Void) {
            self.onRawCode = onRawCode
        }

        func dataScanner(
            _ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]
        ) {
            handle(addedItems, in: dataScanner)
        }

        func dataScanner(
            _ dataScanner: DataScannerViewController, didUpdate updatedItems: [RecognizedItem], allItems: [RecognizedItem]
        ) {
            handle(updatedItems, in: dataScanner)
        }

        private func handle(_ items: [RecognizedItem], in scanner: DataScannerViewController) {
            guard !handled else { return }
            for item in items {
                guard case .barcode(let barcode) = item, let raw = barcode.payloadStringValue else { continue }
                guard Barcode.normalized(raw) != nil else { continue }
                handled = true
                scanner.stopScanning()
                onRawCode(raw)
                return
            }
        }
    }
}

/// Hosts DataScannerViewController and starts scanning when it appears.
@MainActor
final class ScannerHostController: UIViewController {
    var scanner: DataScannerViewController?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        guard let scanner else { return }
        addChild(scanner)
        scanner.view.frame = view.bounds
        scanner.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(scanner.view)
        scanner.didMove(toParent: self)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        try? scanner?.startScanning()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        scanner?.stopScanning()
    }
}
