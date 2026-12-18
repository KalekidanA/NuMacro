// Sources/Features/Scans/DocumentCameraView.swift — camera document scanner for body scan reports.
import AVFoundation
import SwiftUI
import UIKit
import VisionKit

/// Wraps VisionKit's document camera and hands page images back as JPEG data.
struct DocumentCameraView: UIViewControllerRepresentable {
    let onImages: ([Data]) -> Void
    let onCancel: () -> Void
    let onFailure: () -> Void

    /// False on devices without a document camera (and in the simulator).
    static var isSupported: Bool {
        VNDocumentCameraViewController.isSupported
    }

    /// Whether the "Scan with camera" row should be offered. Denied or restricted hides it.
    static var showsCameraRow: Bool {
        guard isSupported else { return false }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized, .notDetermined: return true
        default: return false
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: VNDocumentCameraViewController, context: Context) {}

    @MainActor
    final class Coordinator: NSObject, @preconcurrency VNDocumentCameraViewControllerDelegate {
        private let parent: DocumentCameraView

        init(_ parent: DocumentCameraView) {
            self.parent = parent
        }

        func documentCameraViewController(
            _ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan
        ) {
            var pages: [Data] = []
            for index in 0..<scan.pageCount {
                if let data = scan.imageOfPage(at: index).jpegData(compressionQuality: 0.9) {
                    pages.append(data)
                }
            }
            controller.dismiss(animated: true)
            if pages.isEmpty {
                parent.onFailure()
            } else {
                parent.onImages(pages)
            }
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            controller.dismiss(animated: true)
            parent.onCancel()
        }

        func documentCameraViewController(
            _ controller: VNDocumentCameraViewController, didFailWithError error: Error
        ) {
            controller.dismiss(animated: true)
            parent.onFailure()
        }
    }
}
