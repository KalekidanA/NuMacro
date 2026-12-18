// Tests/ScanModelTests.swift — reading, saving and deleting body scans, and how they recalibrate the profile.
import Foundation
import NuMacroKit
import SwiftData
import Testing
@testable import NuMacro

@MainActor
struct ScanModelTests {
    private let container: ModelContainer
    private let defaults: UserDefaults
    private let calendar: Calendar
    private let start = Date(timeIntervalSince1970: 1_767_268_800) // 2026-01-01 12:00 UTC
    private let day: Double = 86_400

    init() throws {
        container = try AppSchema.makeContainer(inMemory: true)
        defaults = try #require(UserDefaults(suiteName: "tests-\(UUID().uuidString)"))
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        calendar = utc
    }

    private func profile() -> UserProfile {
        UserProfile(
            sex: .male, birthDate: Date(timeIntervalSince1970: 820_454_400), heightCm: 180,
            startWeightKg: 80, startDate: start
        )
    }

    private func makeModel(
        reader: FakeScanReader = FakeScanReader(),
        extractor: FakeScanExtractor = FakeScanExtractor()
    ) throws -> AppModel {
        let model = try AppModel(
            container: container, health: FakeHealth(),
            scanReader: reader, scanExtractor: extractor,
            defaults: defaults, calendar: calendar, now: start
        )
        try model.completeOnboarding(profile(), termsVersion: "1.0", now: start)
        return model
    }

    private func relaunch() throws -> AppModel {
        try AppModel(
            container: container, health: FakeHealth(), defaults: defaults, calendar: calendar, now: start
        )
    }

    private func scan(daysAgo: Double, bodyFat: Double? = nil, weight: Double? = 80, lean: Double? = nil) -> BodyScan {
        BodyScan(
            date: start.addingTimeInterval(-daysAgo * day),
            weightKg: weight,
            bodyFatPercent: bodyFat,
            leanMassKg: lean
        )
    }

    // MARK: Saving and recalibration

    @Test func newestScanWithBodyFatSetsProfileAndKatchTargets() async throws {
        let model = try makeModel()
        let before = try #require(model.targets(on: start))
        let saved = scan(daysAgo: 1, bodyFat: 18)

        try await model.saveScan(saved, logWeight: false, now: start)

        #expect(model.profile?.bodyFatPercent == 18)
        #expect(model.profile?.bodyFatSource == .bodyScan)
        #expect(model.profile?.startDate == start)
        #expect(model.scans.map(\.id) == [saved.id])
        #expect(model.samples.isEmpty)
        let after = try #require(model.targets(on: start))
        #expect(after.calories != before.calories)

        let reopened = try relaunch()
        #expect(reopened.scans.map(\.id) == [saved.id])
        #expect(reopened.profile?.bodyFatSource == .bodyScan)
    }

    @Test func bodyFatFromWeightAndLeanMassIsUsed() async throws {
        let model = try makeModel()
        try await model.saveScan(scan(daysAgo: 1, bodyFat: nil, weight: 80, lean: 60), now: start)

        #expect(model.profile?.bodyFatPercent == 25)
        #expect(model.profile?.bodyFatSource == .bodyScan)
    }

    @Test func olderScanSavedLaterDoesNotChangeProfile() async throws {
        let model = try makeModel()
        try await model.saveScan(scan(daysAgo: 1, bodyFat: 18), now: start)
        try await model.saveScan(scan(daysAgo: 10, bodyFat: 25), now: start)

        #expect(model.profile?.bodyFatPercent == 18)
        #expect(model.profile?.bodyFatSource == .bodyScan)
        #expect(model.scans.count == 2)
        #expect(model.scans.first?.bodyFatPercent == 18)
    }

    @Test func futureDatedScanDoesNotChangeProfile() async throws {
        let model = try makeModel()
        let before = try #require(model.targets(on: start))
        try await model.saveScan(BodyScan(date: start.addingTimeInterval(day), weightKg: 80, bodyFatPercent: 18), now: start)

        #expect(model.profile?.bodyFatPercent == nil)
        #expect(model.profile?.bodyFatSource == nil)
        #expect(model.targets(on: start) == before)
        #expect(model.scans.count == 1)
    }

    @Test func planStartDateStaysTheSame() async throws {
        let model = try makeModel()
        let startDate = try #require(model.profile?.startDate)
        try await model.saveScan(scan(daysAgo: 1, bodyFat: 18), now: start)
        #expect(model.profile?.startDate == startDate)
        #expect(model.profile?.goal == .buildMuscle)
    }

    @Test func weightIsLoggedOnlyWhenAsked() async throws {
        let model = try makeModel()
        try await model.saveScan(scan(daysAgo: 1, bodyFat: 18, weight: 80), logWeight: false, now: start)
        #expect(model.samples.isEmpty)

        let dated = scan(daysAgo: 3, bodyFat: 18, weight: 79.5)
        try await model.saveScan(dated, logWeight: true, now: start)
        #expect(model.samples.count == 1)
        #expect(model.samples.first?.kg == 79.5)
        #expect(model.samples.first?.date == dated.date)
    }

    @Test func scanBMRIsStoredButNotUsedForTargets() async throws {
        let model = try makeModel()
        let before = try #require(model.targets(on: start))
        let withBMR = BodyScan(date: start.addingTimeInterval(-day), restingEnergyKcal: 2_600)
        try await model.saveScan(withBMR, now: start)

        #expect(model.scans.first?.restingEnergyKcal == 2_600)
        #expect(model.targets(on: start) == before)
        #expect(model.profile?.bodyFatPercent == nil)
    }

    // MARK: Deleting

    @Test func deletingNewestScanFallsBackToOlder() async throws {
        let model = try makeModel()
        let older = scan(daysAgo: 10, bodyFat: 24)
        let newer = scan(daysAgo: 1, bodyFat: 18)
        try await model.saveScan(older, now: start)
        try await model.saveScan(newer, now: start)
        #expect(model.profile?.bodyFatPercent == 18)

        try model.deleteScan(newer, now: start)

        #expect(model.scans.map(\.id) == [older.id])
        #expect(model.profile?.bodyFatPercent == 24)
        #expect(model.profile?.bodyFatSource == .bodyScan)
    }

    @Test func deletingOnlyScanKeepsNumberAndDropsTrust() async throws {
        let model = try makeModel()
        let before = try #require(model.targets(on: start))
        let only = scan(daysAgo: 1, bodyFat: 18)
        try await model.saveScan(only, now: start)
        let withScan = try #require(model.targets(on: start))
        #expect(withScan.calories != before.calories)

        try model.deleteScan(only, now: start)

        #expect(model.scans.isEmpty)
        #expect(model.profile?.bodyFatPercent == 18)
        #expect(model.profile?.bodyFatSource == .selfEstimate)
        #expect(model.targets(on: start) == before)

        let reopened = try relaunch()
        #expect(reopened.profile?.bodyFatSource == .selfEstimate)
    }

    @Test func deletingOlderScanLeavesProfileAlone() async throws {
        let model = try makeModel()
        let older = scan(daysAgo: 10, bodyFat: 24)
        let newer = scan(daysAgo: 1, bodyFat: 18)
        try await model.saveScan(older, now: start)
        try await model.saveScan(newer, now: start)

        try model.deleteScan(older, now: start)

        #expect(model.profile?.bodyFatPercent == 18)
        #expect(model.profile?.bodyFatSource == .bodyScan)
        #expect(model.scans.map(\.id) == [newer.id])
    }

    @Test func deleteAllDataRemovesScans() async throws {
        let model = try makeModel()
        try await model.saveScan(scan(daysAgo: 1, bodyFat: 18), now: start)
        #expect(model.scans.count == 1)

        try await model.deleteAllData()

        #expect(model.scans.isEmpty)
        let reopened = try relaunch()
        #expect(reopened.scans.isEmpty)
    }

    // MARK: Reading

    @Test func modelFailureStillGivesParserDraft() async throws {
        let reader = FakeScanReader(text: [
            "Body Fat 18.4 %",
            "Weight 73.2 kg",
            "Lean Body Mass 59.8 kg"
        ])
        let model = try makeModel(reader: reader, extractor: FakeScanExtractor(answer: nil))

        let draft = await model.readScan(from: .pdf(URL(fileURLWithPath: "/tmp/report.pdf")))

        #expect(draft.bodyFatPercent == 18.4)
        #expect(draft.weightKg == 73.2)
        #expect(draft.leanMassKg == 59.8)
        #expect(draft.flags.isEmpty)
    }

    @Test func modelStringsFillMissingFieldsOnly() async throws {
        let reader = FakeScanReader(text: ["Weight 73.2 kg", "Body Fat 18.4 %"])
        let extractor = FakeScanExtractor(answer: ScanModelFields(weight: "73.2 kg", bodyFatPercent: "18.4 %", leanMass: "59.8 kg"))
        let model = try makeModel(reader: reader, extractor: extractor)

        let draft = await model.readScan(from: .images([Data([0x01])]))

        #expect(draft.bodyFatPercent == 18.4)
        // "59.8 kg" isn't in the text, so the model isn't believed about lean mass.
        #expect(draft.leanMassKg == nil)
    }

    @Test func noTextGivesEmptyDraft() async throws {
        let model = try makeModel(reader: FakeScanReader(text: []), extractor: FakeScanExtractor(answer: ScanModelFields(weight: "80 kg")))

        let fromPDF = await model.readScan(from: .pdf(URL(fileURLWithPath: "/tmp/report.pdf")))
        let typed = await model.readScan(from: .typed)

        #expect(fromPDF == ScanDraft())
        #expect(typed == ScanDraft())
    }

    @Test func readerFailureGivesEmptyDraft() async throws {
        var reader = FakeScanReader()
        reader.fails = true
        let model = try makeModel(reader: reader)

        let draft = await model.readScan(from: .images([]))
        #expect(draft == ScanDraft())
    }
}
