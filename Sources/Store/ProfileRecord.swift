// Sources/Store/ProfileRecord.swift — the saved profile and Terms acceptance. One record per app.
import Foundation
import NuMacroKit
import SwiftData

@Model
final class ProfileRecord {
    /// The whole `UserProfile`, encoded, so new profile fields never need a database migration.
    private(set) var profileJSON: Data
    var termsVersion: String
    var termsAcceptedAt: Date
    private(set) var createdAt: Date
    private(set) var updatedAt: Date

    init(_ kit: UserProfile, termsVersion: String, now: Date) throws {
        self.profileJSON = try JSONEncoder().encode(kit)
        self.termsVersion = termsVersion
        self.termsAcceptedAt = now
        self.createdAt = now
        self.updatedAt = now
    }

    var kit: UserProfile {
        get throws { try JSONDecoder().decode(UserProfile.self, from: profileJSON) }
    }

    func update(_ kit: UserProfile, now: Date) throws {
        profileJSON = try JSONEncoder().encode(kit)
        updatedAt = now
    }
}
