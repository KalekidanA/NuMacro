// Sources/Scanning/DocumentTextReader.swift — reads text lines from a scan report PDF or photos, on this phone.
import Foundation
import PDFKit
import UIKit
import Vision

protocol DocumentTextReading: Sendable {
    /// All recognized lines in reading order. Empty when there is no readable text.
    func lines(from source: ScanSource) async throws -> [String]
}

struct DocumentTextReader: DocumentTextReading {
    private static let maxPages = 20
    private static let maxCharacters = 20_000
    /// Pages with less text than this are probably scans of paper, so they go through Vision.
    private static let minimumPageText = 40

    func lines(from source: ScanSource) async throws -> [String] {
        switch source {
        case .typed:
            return []
        case .pdf(let url):
            let task = Task.detached(priority: .userInitiated) {
                Self.readPDF(url)
            }
            let read = await withTaskCancellationHandler {
                await task.value
            } onCancel: {
                task.cancel()
            }
            return Self.limited(read)
        case .images(let data):
            let task = Task.detached(priority: .userInitiated) {
                Self.readImages(data)
            }
            let read = await withTaskCancellationHandler {
                await task.value
            } onCancel: {
                task.cancel()
            }
            return Self.limited(read)
        }
    }

    // MARK: Reading

    private static func readPDF(_ url: URL) -> [String] {
        guard let document = PDFDocument(url: url) else { return [] }
        var result: [String] = []
        let pages = min(document.pageCount, maxPages)
        for index in 0..<pages {
            if Task.isCancelled { break }
            guard let page = document.page(at: index) else { continue }
            let text = (page.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if text.count >= minimumPageText {
                result.append(contentsOf: text.split(whereSeparator: \.isNewline).map(String.init))
            } else if let image = render(page), let recognized = recognize(image) {
                result.append(contentsOf: recognized)
            }
            if characterCount(result) >= maxCharacters { break }
        }
        return result
    }

    private static func readImages(_ data: [Data]) -> [String] {
        var result: [String] = []
        for item in data.prefix(maxPages) {
            if Task.isCancelled { break }
            guard let image = UIImage(data: item), let recognized = recognize(image) else { continue }
            result.append(contentsOf: recognized)
            if characterCount(result) >= maxCharacters { break }
        }
        return result
    }

    /// Draws a PDF page as a white-background image for Vision.
    private static func render(_ page: PDFPage) -> UIImage? {
        let bounds = page.bounds(for: .mediaBox)
        guard bounds.width > 0, bounds.height > 0 else { return nil }
        let scale = min(3, max(1, 2_000 / bounds.width))
        let size = CGSize(width: bounds.width * scale, height: bounds.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            context.cgContext.translateBy(x: 0, y: size.height)
            context.cgContext.scaleBy(x: scale, y: -scale)
            page.draw(with: .mediaBox, to: context.cgContext)
        }
    }

    private static func recognize(_ image: UIImage) -> [String]? {
        guard let cgImage = image.cgImage else { return nil }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return nil
        }
        let observations = (request.results ?? []).sorted { lhs, rhs in
            let left = lhs.boundingBox
            let right = rhs.boundingBox
            if abs(left.maxY - right.maxY) > 0.02 { return left.maxY > right.maxY }
            return left.minX < right.minX
        }
        return observations.compactMap { $0.topCandidates(1).first?.string }
    }

    // MARK: Limits

    private static func characterCount(_ lines: [String]) -> Int {
        lines.reduce(0) { $0 + $1.count }
    }

    /// Drops blank lines and keeps the whole output under the character cap.
    private static func limited(_ lines: [String]) -> [String] {
        var result: [String] = []
        var total = 0
        for raw in lines {
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            if total + line.count > maxCharacters {
                let room = maxCharacters - total
                if room > 0 { result.append(String(line.prefix(room))) }
                break
            }
            result.append(line)
            total += line.count
        }
        return result
    }
}
