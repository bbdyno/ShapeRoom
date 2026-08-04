import Foundation

/// A device-local profile identifier. It is deliberately unrelated to an Apple, CloudKit, or
/// purchase identity and is safe to use only as an opaque local scope.
public struct LocalProfileID: Codable, Hashable, Sendable {
    public let rawValue: UUID
    public init(rawValue: UUID = UUID()) { self.rawValue = rawValue }
}

public enum LocalAvatarStyle: String, Codable, CaseIterable, Sendable {
    case heart
    case star
    case dog
    case cat
    case fish
    case initials
}

public enum PreferredLanguage: String, Codable, CaseIterable, Sendable {
    case device
    case korean
    case english

    public var roomLanguageCode: String {
        switch self {
        case .device: "und"
        case .korean: "ko"
        case .english: "en"
        }
    }
}

public enum ProfileVisibility: String, Codable, CaseIterable, Sendable {
    case localOnly
    case roomMembers
}

public struct LocalUserProfile: Codable, Equatable, Sendable {
    public let id: LocalProfileID
    public var nickname: String
    public var avatarStyle: LocalAvatarStyle
    public var preferredLanguage: PreferredLanguage
    public var visibility: ProfileVisibility
    public var onboardingCompleted: Bool
    public let schemaVersion: Int

    public init(
        id: LocalProfileID = LocalProfileID(),
        nickname: String,
        avatarStyle: LocalAvatarStyle,
        preferredLanguage: PreferredLanguage = .device,
        visibility: ProfileVisibility = .localOnly,
        onboardingCompleted: Bool,
        schemaVersion: Int = 1
    ) throws {
        let trimmed = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...24).contains(trimmed.count), !trimmed.contains("\n"), schemaVersion == 1 else {
            throw LocalProfileError.invalidNickname
        }
        self.id = id
        self.nickname = trimmed
        self.avatarStyle = avatarStyle
        self.preferredLanguage = preferredLanguage
        self.visibility = visibility
        self.onboardingCompleted = onboardingCompleted
        self.schemaVersion = schemaVersion
    }

    public static func skippedDefault() -> LocalUserProfile {
        try! LocalUserProfile(
            nickname: "Shape Runner",
            avatarStyle: .initials,
            onboardingCompleted: true
        )
    }
}

public enum LocalProfileError: Error, Equatable, Sendable {
    case invalidNickname
    case corruptStorage
    case writeFailed
}

public protocol LocalProfileRepository: Sendable {
    func load() async throws -> LocalUserProfile?
    func save(_ profile: LocalUserProfile) async throws
    func reset() async throws
}

/// JSON is atomically replaced so an interrupted onboarding write never exposes a partial
/// profile. The file contains local preference data only.
public actor FileLocalProfileRepository: LocalProfileRepository {
    private let fileURL: URL
    private let fileManager: FileManager

    public init(fileURL: URL, fileManager: FileManager = .default) {
        self.fileURL = fileURL
        self.fileManager = fileManager
    }

    public func load() throws -> LocalUserProfile? {
        guard fileManager.fileExists(atPath: fileURL.path) else { return nil }
        do {
            return try JSONDecoder().decode(LocalUserProfile.self, from: Data(contentsOf: fileURL))
        } catch {
            throw LocalProfileError.corruptStorage
        }
    }

    public func save(_ profile: LocalUserProfile) throws {
        do {
            try fileManager.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(profile).write(to: fileURL, options: .atomic)
        } catch {
            throw LocalProfileError.writeFailed
        }
    }

    public func reset() throws {
        guard fileManager.fileExists(atPath: fileURL.path) else { return }
        do { try fileManager.removeItem(at: fileURL) }
        catch { throw LocalProfileError.writeFailed }
    }
}

public struct CloudProfileProjection: Codable, Equatable, Sendable {
    public let opaqueProfileID: String
    public let nickname: String
    public let avatarStyle: LocalAvatarStyle
    public let language: String

    public init(profile: LocalUserProfile) {
        opaqueProfileID = profile.id.rawValue.uuidString.lowercased()
        nickname = profile.nickname
        avatarStyle = profile.avatarStyle
        language = profile.preferredLanguage.roomLanguageCode
    }
}

/// MemberData intentionally knows no CloudKit or RoomData type. AppServices supplies the adapter
/// when an explicit room action needs a projection.
public protocol CloudUserProfileRepository: Sendable {
    func saveProjection(_ projection: CloudProfileProjection) async throws
    func clearProjection(opaqueProfileID: String) async throws
}

public struct UnavailableCloudUserProfileRepository: CloudUserProfileRepository {
    public init() {}
    public func saveProjection(_: CloudProfileProjection) async throws {}
    public func clearProjection(opaqueProfileID _: String) async throws {}
}

public actor LocalProfileService {
    private let repository: any LocalProfileRepository

    public init(repository: any LocalProfileRepository) { self.repository = repository }

    public func load() async throws -> LocalUserProfile? { try await repository.load() }

    public func complete(
        nickname: String,
        avatarStyle: LocalAvatarStyle,
        preferredLanguage: PreferredLanguage,
        visibility: ProfileVisibility
    ) async throws -> LocalUserProfile {
        let profile = try LocalUserProfile(
            nickname: nickname,
            avatarStyle: avatarStyle,
            preferredLanguage: preferredLanguage,
            visibility: visibility,
            onboardingCompleted: true
        )
        try await repository.save(profile)
        return profile
    }

    public func skip() async throws -> LocalUserProfile {
        let profile = LocalUserProfile.skippedDefault()
        try await repository.save(profile)
        return profile
    }

    public func update(_ profile: LocalUserProfile) async throws -> LocalUserProfile {
        try await repository.save(profile)
        return profile
    }

    public func reset() async throws { try await repository.reset() }
}
