import Foundation

public struct MemberID: Codable, Hashable, Sendable { public let rawValue: String; public init(rawValue: String) { self.rawValue = rawValue } }
public enum MemberSignInMethod: String, Codable, Sendable { case apple, demo }
public struct MemberProfile: Codable, Equatable, Sendable {
    public let id: MemberID; public var displayName: String; public let signInMethod: MemberSignInMethod; public let createdAt: Date
    public init(id: MemberID, displayName: String, signInMethod: MemberSignInMethod, createdAt: Date = Date()) throws { let value = displayName.trimmingCharacters(in: .whitespacesAndNewlines); guard (1...40).contains(value.count) else { throw MemberDataError.invalidDisplayName }; self.id = id; self.displayName = value; self.signInMethod = signInMethod; self.createdAt = createdAt }
}
public struct MemberSession: Codable, Equatable, Sendable { public let memberID: MemberID; public let method: MemberSignInMethod; public init(memberID: MemberID, method: MemberSignInMethod) { self.memberID = memberID; self.method = method } }
public enum MemberDataError: Error, Equatable, Sendable { case signedOut, invalidDisplayName, unavailable, demoDisabled, missingProfile, deletionUnavailable }

public protocol MemberSessionStoring: Sendable { func restoreSession() async -> MemberSession?; func saveSession(_ session: MemberSession) async throws; func clearSession() async }
public protocol MemberProfileRepository: Sendable { func profile(for id: MemberID) async throws -> MemberProfile?; func save(_ profile: MemberProfile) async throws; func requestDeletion(for id: MemberID) async throws }
/// CloudKit belongs behind this boundary. A production app must inject an approved backing; it never silently makes an anonymous session.
public protocol MemberCloudBacking: Sendable { func loadProfile(id: MemberID) async throws -> MemberProfile?; func saveProfile(_ profile: MemberProfile) async throws; func requestDeletion(id: MemberID) async throws }
public struct UnavailableMemberCloudBacking: MemberCloudBacking { public init() {} ; public func loadProfile(id: MemberID) async throws -> MemberProfile? { throw MemberDataError.unavailable }; public func saveProfile(_: MemberProfile) async throws { throw MemberDataError.unavailable }; public func requestDeletion(id: MemberID) async throws { throw MemberDataError.deletionUnavailable } }

public actor LocalMemberRepository: MemberSessionStoring, MemberProfileRepository {
    private struct Snapshot: Codable { var session: MemberSession?; var profiles: [String: MemberProfile]; var deletionRequests: Set<String> }
    private let fileURL: URL; private var snapshot: Snapshot
    public init(fileURL: URL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!.appendingPathComponent("ShapeRoom/member.json")) {
        self.fileURL = fileURL
        self.snapshot = (try? JSONDecoder().decode(Snapshot.self, from: Data(contentsOf: fileURL))) ?? Snapshot(session: nil, profiles: [:], deletionRequests: [])
    }
    public func restoreSession() -> MemberSession? { snapshot.session }
    public func saveSession(_ session: MemberSession) throws { snapshot.session = session; try persist() }
    public func clearSession() { snapshot.session = nil; try? persist() }
    public func profile(for id: MemberID) -> MemberProfile? { snapshot.profiles[id.rawValue] }
    public func save(_ profile: MemberProfile) throws { snapshot.profiles[profile.id.rawValue] = profile; try persist() }
    public func requestDeletion(for id: MemberID) throws { guard snapshot.profiles[id.rawValue] != nil else { throw MemberDataError.missingProfile }; snapshot.deletionRequests.insert(id.rawValue); snapshot.profiles.removeValue(forKey: id.rawValue); snapshot.session = nil; try persist() }
    public func hasDeletionRequest(for id: MemberID) -> Bool { snapshot.deletionRequests.contains(id.rawValue) }
    private func persist() throws { try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true); try JSONEncoder().encode(snapshot).write(to: fileURL, options: .atomic) }
}

public struct MemberSessionService: Sendable {
    private let sessions: any MemberSessionStoring; private let profiles: any MemberProfileRepository
    public init(sessions: any MemberSessionStoring, profiles: any MemberProfileRepository) { self.sessions = sessions; self.profiles = profiles }
    public func restore() async throws -> MemberProfile? { guard let session = await sessions.restoreSession() else { return nil }; guard let profile = try await profiles.profile(for: session.memberID) else { await sessions.clearSession(); return nil }; return profile }
    public func establish(id: MemberID, method: MemberSignInMethod, suggestedName: String?) async throws -> MemberProfile { let existing = try await profiles.profile(for: id); let profile: MemberProfile; if let existing { profile = existing } else { profile = try MemberProfile(id: id, displayName: suggestedName?.isEmpty == false ? suggestedName! : "Shape Runner", signInMethod: method) }; try await profiles.save(profile); try await sessions.saveSession(.init(memberID: id, method: method)); return profile }
    public func update(_ profile: MemberProfile) async throws -> MemberProfile { try await profiles.save(profile); return profile }
    public func signOut() async { await sessions.clearSession() }
    public func requestDeletion(_ profile: MemberProfile) async throws { try await profiles.requestDeletion(for: profile.id) }
}
