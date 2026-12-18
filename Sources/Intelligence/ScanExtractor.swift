// Sources/Intelligence/ScanExtractor.swift — copies body-scan values from report text with Apple's on-device model.
import FoundationModels
import NuMacroKit

/// Copies values from a report's text. Never converts units or invents numbers.
protocol ScanExtracting: Sendable {
    var isAvailable: Bool { get }
    func fields(from lines: [String]) async throws -> ScanModelFields
}

struct ScanExtractor: ScanExtracting {
    @Generable
    struct ExtractedScan {
        @Guide(description: "The report date copied exactly as written, like '2026-12-01'. Empty when the report has none")
        var reportDate: String
        @Guide(description: "The body weight copied exactly with its unit, like '73.2 kg' or '161 lb'. Empty when absent")
        var weight: String
        @Guide(description: "The body fat percentage copied exactly, like '18.4 %'. Not body fat mass. Empty when absent")
        var bodyFatPercent: String
        @Guide(description: "The lean body mass copied exactly with its unit, like '61.2 kg'. Not soft lean mass. Empty when absent")
        var leanMass: String
        @Guide(description: "The fat mass copied exactly with its unit, like '17.9 kg'. Empty when absent")
        var fatMass: String
        @Guide(description: "The bone mass copied exactly with its unit. Empty when absent")
        var boneMass: String
        @Guide(description: "The visceral fat level copied exactly, like '8'. Empty when absent")
        var visceralFat: String
        @Guide(description: "The skeletal muscle mass copied exactly with its unit. Empty when absent")
        var skeletalMuscleMass: String
        @Guide(description: "The resting energy or BMR copied exactly with its unit, like '1,650 kcal'. Empty when absent")
        var restingEnergy: String
        @Guide(description: "The scan type from the report title: 'DEXA', 'InBody', or empty for any other report")
        var kind: String
    }

    private static let instructions = """
        Copy numbers and units from a body-composition report exactly as they are written.
        Never convert units, never do arithmetic, and never guess a value that isn't in the text.
        Leave a field as an empty string when it is absent or unclear.
        Copy each value with the unit shown next to it, like "73.2 kg" or "18.4 %".
        "Body fat" means the percentage; "body fat mass" is the fat mass.
        "Lean body mass" is the lean mass; "soft lean mass" is not.
        """

    var isAvailable: Bool {
        let model = SystemLanguageModel.default
        return model.availability == .available && model.supportsLocale()
    }

    func fields(from lines: [String]) async throws -> ScanModelFields {
        // A new session each time, so one report never changes the next.
        let session = LanguageModelSession(instructions: Self.instructions)
        let options = GenerationOptions(samplingMode: .greedy)
        let response = try await session.respond(
            to: lines.joined(separator: "\n"), generating: ExtractedScan.self, options: options
        )
        let content = response.content
        return ScanModelFields(
            reportDate: content.reportDate,
            weight: content.weight,
            bodyFatPercent: content.bodyFatPercent,
            leanMass: content.leanMass,
            fatMass: content.fatMass,
            boneMass: content.boneMass,
            visceralFat: content.visceralFat,
            skeletalMuscleMass: content.skeletalMuscleMass,
            restingEnergy: content.restingEnergy,
            kind: content.kind
        )
    }
}
