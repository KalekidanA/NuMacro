// Sources/App/AppModel+Scans.swift — reading, saving and deleting body-scan reports, and the profile change they make.
import Foundation
import NuMacroKit
import OSLog
import SwiftData

private let scanLogger = Logger(subsystem: "com.upbeamtech.numacro", category: "scans")
private let bodyFatScanKey = "bodyFatScanID"

/// Where a scan draft is read from.
enum ScanSource: Sendable {
    case pdf(URL)
    case images([Data])
    case typed
}

extension AppModel {
    /// False without Apple Intelligence, or while its model is still downloading. Typing still works.
    var canExtractScans: Bool { scanExtractor.isAvailable }

    /// Reads a report into a checked draft. No readable text gives an empty draft; a model failure
    /// still gives what the plain text parser found. Never throws.
    func readScan(from source: ScanSource) async -> ScanDraft {
        if case .typed = source { return ScanDraft() }
        let lines: [String]
        do {
            lines = try await scanReader.lines(from: source)
        } catch {
            scanLogger.error("Could not read a scan document: \(error.localizedDescription)")
            return ScanDraft()
        }
        guard !lines.isEmpty else { return ScanDraft() }
        var modelFields: ScanModelFields?
        if canExtractScans {
            do {
                modelFields = try await scanExtractor.fields(from: lines)
            } catch {
                scanLogger.error("Could not read scan values with the model: \(error.localizedDescription)")
            }
        }
        return ScanValidator.check(ScanParser.parse(lines: lines, modelFields: modelFields))
    }

    /// Saves a confirmed scan. If it is the newest past-dated scan with a body fat value, the profile
    /// takes that value as `.bodyScan` through `updateProfile`, so the plan doesn't restart.
    /// `logWeight` also logs the scan's weight in the weigh-in log.
    func saveScan(_ scan: BodyScan, logWeight alsoLogsWeight: Bool = false, now: Date = .now) async throws {
        try save { context.insert(try ScanRecord(scan)) }
        try reloadScans()
        if let profile, let bodyFat = Self.bodyFatPercent(of: scan), scan.date <= now,
           !scans.contains(where: { $0.id != scan.id && $0.date > scan.date }) {
            var edited = profile
            edited.bodyFatPercent = bodyFat
            edited.bodyFatSource = .bodyScan
            try updateProfile(edited, now: now)
            defaults.set(scan.id.uuidString, forKey: bodyFatScanKey)
        }
        if alsoLogsWeight, let kg = scan.weightKg {
            try await logWeight(kg: kg, date: scan.date)
        }
    }

    /// Deletes a scan. If it set the profile's body fat, the next newest scan takes over, or the
    /// number stays and its source drops to `.selfEstimate`.
    func deleteScan(_ scan: BodyScan, now: Date = .now) throws {
        guard let record = try scanRecord(scan.id) else { return }
        try save { context.delete(record) }
        try reloadScans()
        guard defaults.string(forKey: bodyFatScanKey) == scan.id.uuidString,
              var edited = profile, edited.bodyFatSource == .bodyScan else { return }
        let fallback = scans.first { candidate in
            candidate.date <= now && Self.bodyFatPercent(of: candidate) != nil
        }
        if let fallback, let value = Self.bodyFatPercent(of: fallback) {
            edited.bodyFatPercent = value
            edited.bodyFatSource = .bodyScan
            try updateProfile(edited, now: now)
            defaults.set(fallback.id.uuidString, forKey: bodyFatScanKey)
        } else {
            edited.bodyFatSource = .selfEstimate
            try updateProfile(edited, now: now)
            defaults.removeObject(forKey: bodyFatScanKey)
        }
    }

    /// Clears the scan body-fat link. Only needed after deleting everything.
    func forgetScans() {
        defaults.removeObject(forKey: bodyFatScanKey)
    }

    // MARK: Values

    /// The scan's body fat %, or one worked out from weight and lean mass when only those are known.
    private static func bodyFatPercent(of scan: BodyScan) -> Double? {
        let value: Double?
        if let bodyFat = scan.bodyFatPercent {
            value = bodyFat
        } else if let weight = scan.weightKg, weight > 0, let lean = scan.leanMassKg, lean > 0 {
            value = UnitConverter.roundHalfUp((weight - lean) / weight * 100, decimals: 1)
        } else {
            value = nil
        }
        guard let value, (3...60).contains(value) else { return nil }
        return value
    }

    // MARK: Storage

    /// Reads saved scans newest first. Called at launch and after deleting everything.
    func reloadScans() throws {
        scans = try context.fetch(FetchDescriptor<ScanRecord>(sortBy: [SortDescriptor(\.date, order: .reverse)]))
            .map { try $0.kit }
    }

    private func scanRecord(_ id: UUID) throws -> ScanRecord? {
        try context.fetch(FetchDescriptor<ScanRecord>(predicate: #Predicate { $0.id == id })).first
    }
}
