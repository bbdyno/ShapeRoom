import Observation
import SwiftUI
import Foundation
import AppCore
import DesignSystem
import Domain
import RoomData

public enum FeatureRoomsBoundary { public static let isBootstrap = false }

public struct RoomSummary: Identifiable, Equatable, Sendable {
    public let id: RoomID
    public let title: String
    public let memberCount: Int
    public let challengeState: RoomChallengeState?

    public init(id: RoomID, title: String, memberCount: Int, challengeState: RoomChallengeState?) {
        self.id = id
        self.title = title
        self.memberCount = memberCount
        self.challengeState = challengeState
    }
}

public struct RoomShareableRoute: Identifiable, Equatable, Sendable {
    public let id: RouteProjectID
    public let shapeName: String
    public let distanceMeters: Double

    public init(id: RouteProjectID, shapeName: String, distanceMeters: Double) {
        self.id = id
        self.shapeName = shapeName
        self.distanceMeters = distanceMeters
    }
}

public struct RoomShareableResult: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let distanceMeters: Double
    public let completionLabel: String

    public init(id: UUID, distanceMeters: Double, completionLabel: String) {
        self.id = id
        self.distanceMeters = distanceMeters
        self.completionLabel = completionLabel
    }
}

public struct RoomMemberSummary: Identifiable, Equatable, Sendable {
    public let id: RoomMemberID
    public let nickname: String
    public let role: RoomMembershipRole

    public init(id: RoomMemberID, nickname: String, role: RoomMembershipRole) {
        self.id = id
        self.nickname = nickname
        self.role = role
    }
}

public struct RoomChallengeSummary: Equatable, Sendable {
    public let state: RoomChallengeState
    public let shapeName: String
    public let normalizedPath: NormalizedPath

    public init(state: RoomChallengeState, shapeName: String, normalizedPath: NormalizedPath) {
        self.state = state
        self.shapeName = shapeName
        self.normalizedPath = normalizedPath
    }
}

public struct RoomResultSummary: Identifiable, Equatable, Sendable {
    public let id: String
    public let memberID: RoomMemberID
    public let memberName: String
    public let normalizedArtwork: NormalizedPath
    public let completionBand: RoomCompletionBand
    public let message: String?

    public init(
        id: String,
        memberID: RoomMemberID,
        memberName: String,
        normalizedArtwork: NormalizedPath,
        completionBand: RoomCompletionBand,
        message: String?
    ) {
        self.id = id
        self.memberID = memberID
        self.memberName = memberName
        self.normalizedArtwork = normalizedArtwork
        self.completionBand = completionBand
        self.message = message
    }
}

public struct RoomRecapSummary: Equatable, Sendable {
    public let memberCount: Int
    public let submittedCount: Int

    public init(memberCount: Int, submittedCount: Int) {
        self.memberCount = memberCount
        self.submittedCount = submittedCount
    }
}

public struct RoomDetailSnapshot: Identifiable, Equatable, Sendable {
    public let id: RoomID
    public let title: String
    public let members: [RoomMemberSummary]
    public let challenge: RoomChallengeSummary?
    public let results: [RoomResultSummary]
    public let recap: RoomRecapSummary?
    public let currentMemberID: RoomMemberID?
    public let canManageChallenge: Bool
    public let invitationURL: URL?

    public init(
        id: RoomID,
        title: String,
        members: [RoomMemberSummary],
        challenge: RoomChallengeSummary?,
        results: [RoomResultSummary] = [],
        recap: RoomRecapSummary? = nil,
        currentMemberID: RoomMemberID? = nil,
        canManageChallenge: Bool = false,
        invitationURL: URL? = nil
    ) {
        self.id = id
        self.title = title
        self.members = members
        self.challenge = challenge
        self.results = results
        self.recap = recap
        self.currentMemberID = currentMemberID
        self.canManageChallenge = canManageChallenge
        self.invitationURL = invitationURL
    }
}

/// Only AppServices may bridge this presentation protocol to CloudData. There is deliberately no
/// local-room fallback implementation for normal production use.
public protocol RoomExperienceProviding: Sendable {
    func accessState() async -> RoomAccessState
    func rooms() async throws -> [RoomSummary]
    func roomDetail(_ roomID: RoomID) async throws -> RoomDetailSnapshot
    func shareableRoutes() async throws -> [RoomShareableRoute]
    func shareableResults() async throws -> [RoomShareableResult]
    func shareRoute(_ routeID: RouteProjectID, to roomID: RoomID) async throws
    func publishResult(_ resultID: UUID, to roomID: RoomID) async throws
    func createRoom(title: String) async throws -> RoomSummary
    func refresh() async throws
    func advanceChallenge(_ roomID: RoomID) async throws
    func react(to resultID: String, in roomID: RoomID, emoji: RoomReactionEmoji) async throws
    func report(memberID: RoomMemberID, in roomID: RoomID, reason: RoomReportReason) async throws
    func block(memberID: RoomMemberID) async throws
}

public extension RoomExperienceProviding {
    func shareableResults() async throws -> [RoomShareableResult] { [] }
    func publishResult(_ resultID: UUID, to roomID: RoomID) async throws { throw RoomDataError.iCloudUnavailable }
    func advanceChallenge(_ roomID: RoomID) async throws { throw RoomDataError.iCloudUnavailable }
    func react(to resultID: String, in roomID: RoomID, emoji: RoomReactionEmoji) async throws {
        throw RoomDataError.iCloudUnavailable
    }
    func report(memberID: RoomMemberID, in roomID: RoomID, reason: RoomReportReason) async throws {
        throw RoomDataError.iCloudUnavailable
    }
    func block(memberID: RoomMemberID) async throws { throw RoomDataError.iCloudUnavailable }
}

@MainActor
@Observable
public final class RoomsViewModel {
    public private(set) var access: RoomAccessState = .iCloudUnavailable(.retry)
    public private(set) var rooms: [RoomSummary] = []
    public private(set) var shareableRoutes: [RoomShareableRoute] = []
    public private(set) var isLoading = false
    public private(set) var isCreating = false
    public private(set) var message: String?

    private let experience: any RoomExperienceProviding

    public init(experience: any RoomExperienceProviding) { self.experience = experience }

    public func load() async {
        isLoading = true
        defer { isLoading = false }
        access = await experience.accessState()
        guard access == .ready else {
            rooms = []
            message = SRStrings.text("rooms.unavailable")
            return
        }
        do {
            async let loadedRooms = experience.rooms()
            async let loadedRoutes = experience.shareableRoutes()
            (rooms, shareableRoutes) = try await (loadedRooms, loadedRoutes)
            message = nil
        }
        catch { message = "Private Rooms could not be refreshed. Try again when iCloud is available." }
    }

    public func create(title: String) async {
        guard access == .ready, !isCreating else { return }
        isCreating = true
        defer { isCreating = false }
        do {
            let room = try await experience.createRoom(title: title)
            rooms.append(room)
            rooms.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
            message = "Private Room created."
        } catch {
            message = "The Room was not created. No local social replacement was used."
        }
    }

    public func retry() async {
        do { try await experience.refresh() } catch {}
        await load()
    }

    public func share(_ routeID: RouteProjectID, to roomID: RoomID) async {
        do {
            try await experience.shareRoute(routeID, to: roomID)
            await load()
            message = "Route shape shared. Room members can generate a road-valid version in their own map area."
        } catch {
            message = "This route could not be shared. Finish or archive the current Room challenge, then try again."
        }
    }
}

public struct RoomsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var model: RoomsViewModel
    @State private var newRoomTitle = ""
    private let experience: any RoomExperienceProviding
    private let onContinueLocally: () -> Void

    public init(experience: any RoomExperienceProviding, onContinueLocally: @escaping () -> Void) {
        _model = State(initialValue: RoomsViewModel(experience: experience))
        self.experience = experience
        self.onContinueLocally = onContinueLocally
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.five)) {
                RoomsHeader()
                switch model.access {
                case .ready:
                    RoomsAvailableContent(
                        rooms: model.rooms,
                        experience: experience,
                        isLoading: model.isLoading,
                        isCreating: model.isCreating,
                        title: $newRoomTitle,
                        create: {
                            let title = newRoomTitle
                            Task {
                                await model.create(title: title)
                                if model.rooms.contains(where: { $0.title == title.trimmingCharacters(in: .whitespacesAndNewlines) }) {
                                    newRoomTitle = ""
                                }
                            }
                        },
                        retry: { Task { await model.retry() } }
                    )
                case .noICloudAccount, .iCloudUnavailable, .permissionDenied:
                    RoomsUnavailableContent(retry: { Task { await model.retry() } }, continueLocally: onContinueLocally)
                }
                if let message = model.message {
                    Text(message).font(SRTokens.font(.caption))
                }
            }
            .padding(SRTokens.spacing(.five))
            .frame(maxWidth: SRTokens.size(.contentMax), alignment: .leading)
        }
        .background(SRTokens.color(.backgroundCanvas, scheme: colorScheme).ignoresSafeArea())
        .task { await model.load() }
        .accessibilityIdentifier("tab.rooms")
    }
}

private struct RoomsHeader: View {
    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
            Text("ROOMS")
                .font(SRTokens.font(.badge))
            Text("Private, invitation-only rooms")
                .font(SRTokens.font(.display))
            Text("Rooms use iCloud only. There is no public discovery, chat, live member map, or local social substitute.")
                .font(SRTokens.font(.body))
        }
        .accessibilityAddTraits(.isHeader)
    }
}

private struct RoomsUnavailableContent: View {
    let retry: () -> Void
    let continueLocally: () -> Void

    var body: some View {
        SRCard(variant: .warning, isTappable: false, accessibilityLabel: "iCloud unavailable for Rooms") {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                SRIcon(.offline, accessibility: .decorative)
                Text("Rooms need iCloud")
                    .font(SRTokens.font(.title2))
                Text(SRStrings.text("rooms.unavailable"))
                    .font(SRTokens.font(.body))
                SRButton(title: "Retry iCloud", icon: .retry, style: .secondary, action: retry)
                SRButton(title: "Continue in Create", icon: .routeCreate, style: .tertiary, action: continueLocally)
            }
        }
    }
}

private struct RoomsAvailableContent: View {
    let rooms: [RoomSummary]
    let experience: any RoomExperienceProviding
    let isLoading: Bool
    let isCreating: Bool
    @Binding var title: String
    let create: () -> Void
    let retry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.four)) {
            if isLoading {
                ProgressView("Refreshing private Rooms")
            } else if rooms.isEmpty {
                SRStateView(
                    model: try! SRStateViewModel(state: .empty, title: "No private Rooms yet", message: "Create a Room only after iCloud is available. Invitations and challenge reveals remain private."),
                    retryTitle: "Refresh",
                    retryAction: retry
                )
                RoomTitleField(title: $title)
                SRButton(
                    title: isCreating ? "Creating private Room" : "Create private Room",
                    icon: .room,
                    isLoading: isCreating,
                    isDisabled: title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    action: create
                )
            } else {
                ForEach(rooms) { room in
                    RoomSummaryCard(room: room, experience: experience)
                }
                Text("Create another private Room")
                    .font(SRTokens.font(.bodyEmphasis))
                RoomTitleField(title: $title)
                SRButton(
                    title: isCreating ? "Creating private Room" : "Create private Room",
                    icon: .room,
                    style: .secondary,
                    isLoading: isCreating,
                    isDisabled: title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    action: create
                )
            }
        }
    }
}

private struct RoomTitleField: View {
    @Binding var title: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: SRTokens.spacing(.two)) {
            SRIcon(.room, accessibility: .decorative)
            TextField("Room title", text: $title)
                .textFieldStyle(.plain)
                .font(SRTokens.font(.body))
        }
        .padding(.horizontal, SRTokens.spacing(.four))
        .frame(minHeight: SRTokens.size(.buttonRegular))
        .background(
            SRTokens.color(.surfaceBase, scheme: colorScheme),
            in: RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous)
                .stroke(SRTokens.color(.borderSubtle, scheme: colorScheme), lineWidth: 1)
        }
    }
}

private struct RoomSummaryCard: View {
    let room: RoomSummary
    let experience: any RoomExperienceProviding

    var body: some View {
        NavigationLink {
            RoomDetailView(roomID: room.id, experience: experience)
        } label: {
            SRCard(variant: .room, isTappable: true, accessibilityLabel: "Open \(room.title)") {
                VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
                    HStack {
                        SRIcon(.room, accessibility: .decorative)
                        Text(room.title).font(SRTokens.font(.title3))
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                    }
                    Text("\(room.memberCount) private members")
                        .font(SRTokens.font(.caption))
                    Text(challengeText)
                        .font(SRTokens.font(.caption))
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var challengeText: String {
        guard let challengeState = room.challengeState else { return "No challenge yet" }
        return switch challengeState {
        case .scheduled: "Challenge scheduled"
        case .active: "Challenge active"
        case .completed: "Waiting for blind reveal"
        case .revealed: "Recap revealed"
        case .archived: "Room challenge archived"
        }
    }
}

@MainActor
@Observable
final class RoomDetailViewModel {
    private(set) var detail: RoomDetailSnapshot?
    private(set) var routes: [RoomShareableRoute] = []
    private(set) var localResults: [RoomShareableResult] = []
    private(set) var isLoading = false
    private(set) var sharingRouteID: RouteProjectID?
    private(set) var publishingResultID: UUID?
    private(set) var isMutating = false
    private(set) var message: String?

    private let roomID: RoomID
    private let experience: any RoomExperienceProviding

    init(roomID: RoomID, experience: any RoomExperienceProviding) {
        self.roomID = roomID
        self.experience = experience
    }

    func load() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            async let detail = experience.roomDetail(roomID)
            async let routes = experience.shareableRoutes()
            async let results = experience.shareableResults()
            (self.detail, self.routes, self.localResults) = try await (detail, routes, results)
            message = nil
        } catch {
            message = "This private Room could not be loaded. Check iCloud and try again."
        }
    }

    func publish(_ result: RoomShareableResult) async {
        guard publishingResultID == nil else { return }
        publishingResultID = result.id
        defer { publishingResultID = nil }
        do {
            try await experience.publishResult(result.id, to: roomID)
            detail = try await experience.roomDetail(roomID)
            message = "Sanitized result submitted to this private Room."
        } catch {
            message = "This result could not be submitted. The challenge must be active, and the result needs normalized artwork."
        }
    }

    func share(_ route: RoomShareableRoute) async {
        guard sharingRouteID == nil else { return }
        sharingRouteID = route.id
        defer { sharingRouteID = nil }
        do {
            try await experience.shareRoute(route.id, to: roomID)
            detail = try await experience.roomDetail(roomID)
            message = "\(route.shapeName) was shared as a private challenge."
        } catch {
            message = "This route could not be shared. Finish or archive the current challenge first."
        }
    }

    func advanceChallenge() async {
        await performMutation(success: "Challenge state updated.") {
            try await experience.advanceChallenge(roomID)
        }
    }

    func react(to resultID: String, emoji: RoomReactionEmoji) async {
        await performMutation(success: "Reaction added.") {
            try await experience.react(to: resultID, in: roomID, emoji: emoji)
        }
    }

    func report(_ memberID: RoomMemberID) async {
        await performMutation(success: "Safety report submitted.") {
            try await experience.report(memberID: memberID, in: roomID, reason: .safety)
        }
    }

    func block(_ memberID: RoomMemberID) async {
        await performMutation(success: "Member blocked on this device and in your private iCloud data.") {
            try await experience.block(memberID: memberID)
        }
    }

    private func performMutation(success: String, operation: () async throws -> Void) async {
        guard !isMutating else { return }
        isMutating = true
        defer { isMutating = false }
        do {
            try await operation()
            detail = try await experience.roomDetail(roomID)
            message = success
        } catch {
            message = "That Room action could not be completed. Refresh iCloud and try again."
        }
    }
}

private struct RoomDetailView: View {
    @State private var model: RoomDetailViewModel
    @Environment(\.colorScheme) private var colorScheme

    init(roomID: RoomID, experience: any RoomExperienceProviding) {
        _model = State(initialValue: RoomDetailViewModel(roomID: roomID, experience: experience))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.five)) {
                if model.isLoading, model.detail == nil {
                    ProgressView("Loading private Room")
                        .frame(maxWidth: .infinity, minHeight: 220)
                } else if let detail = model.detail {
                    RoomDetailContent(
                        detail: detail,
                        routes: model.routes,
                        localResults: model.localResults,
                        sharingRouteID: model.sharingRouteID,
                        publishingResultID: model.publishingResultID,
                        isMutating: model.isMutating,
                        share: { route in Task { await model.share(route) } },
                        publish: { result in Task { await model.publish(result) } },
                        advanceChallenge: { Task { await model.advanceChallenge() } },
                        react: { resultID, emoji in Task { await model.react(to: resultID, emoji: emoji) } },
                        report: { memberID in Task { await model.report(memberID) } },
                        block: { memberID in Task { await model.block(memberID) } }
                    )
                } else {
                    SRStateView(
                        model: try! SRStateViewModel(
                            state: .error,
                            title: "Room unavailable",
                            message: "ShapeRoom could not open this private Room."
                        ),
                        retryTitle: "Try again",
                        retryAction: { Task { await model.load() } }
                    )
                }

                if let message = model.message {
                    Text(message)
                        .font(SRTokens.font(.caption))
                }
            }
            .padding(SRTokens.spacing(.five))
            .frame(maxWidth: SRTokens.size(.contentMax), alignment: .leading)
        }
        .background(SRTokens.color(.backgroundCanvas, scheme: colorScheme).ignoresSafeArea())
        .navigationTitle(model.detail?.title ?? "Room")
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.load() }
    }
}

private struct RoomDetailContent: View {
    let detail: RoomDetailSnapshot
    let routes: [RoomShareableRoute]
    let localResults: [RoomShareableResult]
    let sharingRouteID: RouteProjectID?
    let publishingResultID: UUID?
    let isMutating: Bool
    let share: (RoomShareableRoute) -> Void
    let publish: (RoomShareableResult) -> Void
    let advanceChallenge: () -> Void
    let react: (String, RoomReactionEmoji) -> Void
    let report: (RoomMemberID) -> Void
    let block: (RoomMemberID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.five)) {
            SRCard(variant: .room, isTappable: false, accessibilityLabel: detail.title) {
                VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                    HStack {
                        SRIcon(.room, size: .iconLarge, accessibility: .decorative)
                        VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) {
                            Text(detail.title).font(SRTokens.font(.title2))
                            Text("\(detail.members.count) private members")
                                .font(SRTokens.font(.caption))
                        }
                    }
                    Text("Invitation-only · iCloud private database")
                        .font(SRTokens.font(.caption))
                    if let invitationURL = detail.invitationURL {
                        ShareLink(item: invitationURL) {
                            Label("Invite members", systemImage: "person.badge.plus")
                                .font(SRTokens.font(.button))
                        }
                        .accessibilityIdentifier("room.invite")
                    } else {
                        Text("The private invitation link will appear after CloudKit finishes creating the share.")
                            .font(SRTokens.font(.caption))
                    }
                }
            }

            Text("Challenge")
                .font(SRTokens.font(.title3))
            if let challenge = detail.challenge {
                RoomChallengeCard(
                    challenge: challenge,
                    canManage: detail.canManageChallenge,
                    isMutating: isMutating,
                    advance: advanceChallenge
                )
            } else {
                SRStateView(
                    model: try! SRStateViewModel(
                        state: .empty,
                        title: "No challenge yet",
                        message: "Share one of your saved route shapes to start a private challenge."
                    ),
                    retryTitle: nil,
                    retryAction: nil
                )
            }

            if let challenge = detail.challenge {
                RoomResultSubmissionSection(
                    challenge: challenge,
                    results: localResults,
                    publishingResultID: publishingResultID,
                    publish: publish
                )
                RoomResultsSection(
                    results: detail.results,
                    recap: detail.recap,
                    isMutating: isMutating,
                    react: react
                )
            }

            if detail.challenge == nil {
                Text("Start with a saved route")
                    .font(SRTokens.font(.title3))
                if routes.isEmpty {
                    Text("Create and save a route first. It will appear here without sharing its original coordinates.")
                        .font(SRTokens.font(.body))
                } else {
                    ForEach(routes) { route in
                        SRButton(
                            title: "\(route.shapeName) · \(Int(route.distanceMeters.rounded())) m",
                            icon: .share,
                            style: .secondary,
                            isLoading: sharingRouteID == route.id,
                            isDisabled: sharingRouteID != nil,
                            accessibilityHint: "Share only the normalized route shape with this private Room",
                            action: { share(route) }
                        )
                    }
                }
            }

            Text("Members")
                .font(SRTokens.font(.title3))
            ForEach(detail.members) { member in
                HStack(spacing: SRTokens.spacing(.three)) {
                    Text(String(member.nickname.prefix(2)).uppercased())
                        .font(SRTokens.font(.badge))
                        .frame(width: SRTokens.size(.hitMinimum), height: SRTokens.size(.hitMinimum))
                        .background(.thinMaterial, in: Circle())
                        .accessibilityHidden(true)
                    Text(member.nickname)
                        .font(SRTokens.font(.bodyEmphasis))
                    Spacer()
                    SRBadge(
                        kind: member.role == .host ? .status : .privacy,
                        title: member.role == .host ? "HOST" : "MEMBER",
                        accessibilityLabel: member.role == .host ? "Room host" : "Room member"
                    )
                    if member.id != detail.currentMemberID {
                        Menu {
                            Button("Report for safety", role: .destructive) { report(member.id) }
                            Button("Block member", role: .destructive) { block(member.id) }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .font(.title3)
                        }
                        .disabled(isMutating)
                        .accessibilityLabel("Safety actions for \(member.nickname)")
                    }
                }
            }
        }
    }
}

private struct RoomResultSubmissionSection: View {
    let challenge: RoomChallengeSummary
    let results: [RoomShareableResult]
    let publishingResultID: UUID?
    let publish: (RoomShareableResult) -> Void

    var body: some View {
        if challenge.state == .active || challenge.state == .completed {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                Text("Submit a local result")
                    .font(SRTokens.font(.title3))
                Text("Only normalized artwork and a coarse completion label are uploaded after you tap Submit.")
                    .font(SRTokens.font(.caption))
                if results.isEmpty {
                    Text("Complete a non-manual route with normalized artwork first.")
                        .font(SRTokens.font(.body))
                } else {
                    ForEach(results) { result in
                        SRButton(
                            title: "Submit \(Int(result.distanceMeters.rounded())) m · \(result.completionLabel)",
                            icon: .share,
                            style: .secondary,
                            isLoading: publishingResultID == result.id,
                            isDisabled: publishingResultID != nil,
                            accessibilityHint: "Explicitly approve this sanitized result for the private Room",
                            action: { publish(result) }
                        )
                    }
                }
            }
        }
    }
}

private struct RoomChallengeCard: View {
    let challenge: RoomChallengeSummary
    let canManage: Bool
    let isMutating: Bool
    let advance: () -> Void

    var body: some View {
        SRCard(variant: .route, isTappable: false, accessibilityLabel: "\(challenge.shapeName) challenge") {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                if let previewModel {
                    SRRoutePreview(model: previewModel)
                        .frame(height: 190)
                }
                HStack {
                    VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) {
                        Text("\(challenge.shapeName) challenge")
                            .font(SRTokens.font(.title3))
                        Text(challengeStateText)
                            .font(SRTokens.font(.caption))
                    }
                    Spacer()
                    SRBadge(kind: .reveal, title: challenge.state.rawValue.uppercased(), accessibilityLabel: challengeStateText)
                }
                Text("Each member generates a road-valid route in their own map area. Original coordinates are not shared.")
                    .font(SRTokens.font(.caption))
                if canManage, let actionTitle {
                    SRButton(
                        title: actionTitle,
                        icon: .challenge,
                        style: .secondary,
                        isLoading: isMutating,
                        isDisabled: isMutating,
                        action: advance
                    )
                    .accessibilityIdentifier("room.challenge.advance")
                }
            }
        }
    }

    private var previewModel: SRRoutePreviewModel? {
        guard let stroke = challenge.normalizedPath.strokes.first else { return nil }
        let points = stroke.points.compactMap { try? SRNormalizedPreviewPoint(x: $0.x, y: $0.y) }
        return try? SRRoutePreviewModel(
            style: .normalized,
            state: .content,
            points: points,
            accessibilitySummary: "\(challenge.shapeName) normalized challenge shape"
        )
    }

    private var challengeStateText: String {
        switch challenge.state {
        case .scheduled: "Challenge scheduled"
        case .active: "Challenge active"
        case .completed: "Waiting for blind reveal"
        case .revealed: "Results revealed"
        case .archived: "Challenge archived"
        }
    }

    private var actionTitle: String? {
        switch challenge.state {
        case .scheduled: "Start challenge"
        case .active: "Close submissions"
        case .completed: "Reveal results"
        case .revealed: "Archive challenge"
        case .archived: nil
        }
    }
}

private struct RoomResultsSection: View {
    let results: [RoomResultSummary]
    let recap: RoomRecapSummary?
    let isMutating: Bool
    let react: (String, RoomReactionEmoji) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
            Text("Results")
                .font(SRTokens.font(.title3))
            if let recap {
                Text("\(recap.submittedCount) of \(recap.memberCount) members submitted")
                    .font(SRTokens.font(.caption))
            }
            if results.isEmpty {
                Text("No visible results yet. Blind results remain concealed until the host reveals them.")
                    .font(SRTokens.font(.body))
            } else {
                ForEach(results) { result in
                    RoomResultCard(result: result, isMutating: isMutating, react: react)
                }
            }
        }
    }
}

private struct RoomResultCard: View {
    let result: RoomResultSummary
    let isMutating: Bool
    let react: (String, RoomReactionEmoji) -> Void

    var body: some View {
        SRCard(variant: .route, isTappable: false, accessibilityLabel: "Result by \(result.memberName)") {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                if let previewModel {
                    SRRoutePreview(model: previewModel)
                        .frame(height: 150)
                }
                Text(result.memberName)
                    .font(SRTokens.font(.bodyEmphasis))
                Text(result.completionBand == .completed ? "Completed" : "Completed recently")
                    .font(SRTokens.font(.caption))
                if let message = result.message { Text(message).font(SRTokens.font(.body)) }
                HStack(spacing: SRTokens.spacing(.two)) {
                    ForEach(RoomReactionEmoji.allCases, id: \.self) { emoji in
                        Button(emoji.rawValue) { react(result.id, emoji) }
                            .buttonStyle(.bordered)
                            .disabled(isMutating)
                            .accessibilityLabel("React \(emoji.rawValue) to \(result.memberName)")
                    }
                }
            }
        }
    }

    private var previewModel: SRRoutePreviewModel? {
        guard let stroke = result.normalizedArtwork.strokes.first else { return nil }
        let points = stroke.points.compactMap { try? SRNormalizedPreviewPoint(x: $0.x, y: $0.y) }
        return try? SRRoutePreviewModel(
            style: .visited,
            state: .content,
            points: points,
            accessibilitySummary: "Result shape by \(result.memberName)"
        )
    }
}
