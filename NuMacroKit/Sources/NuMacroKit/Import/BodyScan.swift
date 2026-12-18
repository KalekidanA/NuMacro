// NuMacroKit/Sources/NuMacroKit/Import/BodyScan.swift — body-scan report values, the editable draft and its flags.
import Foundation

public enum ScanKind: String, Codable, Sendable, Equatable, CaseIterable {
    case dexa, inBody, other
}

/// One numeric field of a scan report, used for worked-out values and flags.
public enum ScanField: String, Codable, Sendable, Equatable, Hashable, CaseIterable {
    case weight, bodyFatPercent, leanMass, fatMass, skeletalMuscle, visceralFat, restingEnergy
}

/// Something the confirm screen needs to show about a draft.
public enum ScanFlag: Codable, Sendable, Equatable, Hashable {
    /// The report had a value for this field, but it was outside the accepted range and was dropped.
    case outOfRange(ScanField)
    /// Weight, body fat, lean and fat mass disagree with each other.
    case numbersDontAddUp
}

/// A confirmed scan. Rules are in plan 2.12 "Storage".
public struct BodyScan: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var date: Date
    public var kind: ScanKind
    public var weightKg: Double?
    public var bodyFatPercent: Double?
    public var leanMassKg: Double?
    public var fatMassKg: Double?
    public var skeletalMuscleKg: Double?
    public var visceralFat: Double?
    public var restingEnergyKcal: Double?
    public var workedOutFields: Set<ScanField>

    public init(
        id: UUID = UUID(),
        date: Date,
        kind: ScanKind = .other,
        weightKg: Double? = nil,
        bodyFatPercent: Double? = nil,
        leanMassKg: Double? = nil,
        fatMassKg: Double? = nil,
        skeletalMuscleKg: Double? = nil,
        visceralFat: Double? = nil,
        restingEnergyKcal: Double? = nil,
        workedOutFields: Set<ScanField> = []
    ) {
        self.id = id
        self.date = date
        self.kind = kind
        self.weightKg = weightKg
        self.bodyFatPercent = bodyFatPercent
        self.leanMassKg = leanMassKg
        self.fatMassKg = fatMassKg
        self.skeletalMuscleKg = skeletalMuscleKg
        self.visceralFat = visceralFat
        self.restingEnergyKcal = restingEnergyKcal
        self.workedOutFields = workedOutFields
    }
}

/// What a report reader found before the user confirms it. Every value can be edited or cleared.
public struct ScanDraft: Codable, Sendable, Equatable {
    public var date: Date?
    public var kind: ScanKind
    public var weightKg: Double?
    public var bodyFatPercent: Double?
    public var leanMassKg: Double?
    public var fatMassKg: Double?
    public var skeletalMuscleKg: Double?
    public var visceralFat: Double?
    public var restingEnergyKcal: Double?
    public var workedOut: Set<ScanField>
    public var flags: Set<ScanFlag>

    public init(
        date: Date? = nil,
        kind: ScanKind = .other,
        weightKg: Double? = nil,
        bodyFatPercent: Double? = nil,
        leanMassKg: Double? = nil,
        fatMassKg: Double? = nil,
        skeletalMuscleKg: Double? = nil,
        visceralFat: Double? = nil,
        restingEnergyKcal: Double? = nil,
        workedOut: Set<ScanField> = [],
        flags: Set<ScanFlag> = []
    ) {
        self.date = date
        self.kind = kind
        self.weightKg = weightKg
        self.bodyFatPercent = bodyFatPercent
        self.leanMassKg = leanMassKg
        self.fatMassKg = fatMassKg
        self.skeletalMuscleKg = skeletalMuscleKg
        self.visceralFat = visceralFat
        self.restingEnergyKcal = restingEnergyKcal
        self.workedOut = workedOut
        self.flags = flags
    }
}

extension ScanDraft {
    func value(for field: ScanField) -> Double? {
        switch field {
        case .weight: return weightKg
        case .bodyFatPercent: return bodyFatPercent
        case .leanMass: return leanMassKg
        case .fatMass: return fatMassKg
        case .skeletalMuscle: return skeletalMuscleKg
        case .visceralFat: return visceralFat
        case .restingEnergy: return restingEnergyKcal
        }
    }

    mutating func setValue(_ value: Double?, for field: ScanField) {
        switch field {
        case .weight: weightKg = value
        case .bodyFatPercent: bodyFatPercent = value
        case .leanMass: leanMassKg = value
        case .fatMass: fatMassKg = value
        case .skeletalMuscle: skeletalMuscleKg = value
        case .visceralFat: visceralFat = value
        case .restingEnergy: restingEnergyKcal = value
        }
    }
}
