// Tests/FakeScan.swift — scripted stand-ins for reading a scan report and the on-device model.
import Foundation
import NuMacroKit
@testable import NuMacro

struct FakeScanReader: DocumentTextReading {
    struct Failed: Error {}

    var text: [String] = []
    var fails = false

    func lines(from source: ScanSource) async throws -> [String] {
        if fails { throw Failed() }
        return text
    }
}

struct FakeScanExtractor: ScanExtracting {
    struct Failed: Error {}

    var isAvailable = true
    /// Nil fails like a refusal or a broken model.
    var answer: ScanModelFields?

    func fields(from lines: [String]) async throws -> ScanModelFields {
        guard let answer else { throw Failed() }
        return answer
    }
}
