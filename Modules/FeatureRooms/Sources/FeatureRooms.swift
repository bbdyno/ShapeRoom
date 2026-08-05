import Observation
import SwiftUI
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

/// Only AppServices may bridge this presentation protocol to CloudData. There is deliberately no
/// local-room fallback implementation for normal production use.
public protocol RoomExperienceProviding: Sendable {
    func accessState() async -> RoomAccessState
    func rooms() async throws -> [RoomSummary]
    func shareableRoutes() async throws -> [RoomShareableRoute]
    func shareRoute(_ routeID: RouteProjectID, to roomID: RoomID) async throws
    func createRoom(title: String) async throws -> RoomSummary
    func refresh() async throws
}

@MainActor
@Observable
public final class RoomsViewModel {
    public private(set) var access: RoomAccessState = .iCloudUnavailable(.retry)
    public private(set) var rooms: [RoomSummary] = []
    public private(set) var shareableRoutes: [RoomShareableRoute] = []
    public private(set) var isLoading = false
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
        guard access == .ready else { return }
        do {
            _ = try await experience.createRoom(title: title)
            await load()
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
    private let onContinueLocally: () -> Void

    public init(experience: any RoomExperienceProviding, onContinueLocally: @escaping () -> Void) {
        _model = State(initialValue: RoomsViewModel(experience: experience))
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
                        routes: model.shareableRoutes,
                        isLoading: model.isLoading,
                        title: $newRoomTitle,
                        create: { Task { await model.create(title: newRoomTitle) } },
                        retry: { Task { await model.retry() } },
                        share: { routeID, roomID in Task { await model.share(routeID, to: roomID) } }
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
    let routes: [RoomShareableRoute]
    let isLoading: Bool
    @Binding var title: String
    let create: () -> Void
    let retry: () -> Void
    let share: (RouteProjectID, RoomID) -> Void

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
                SRButton(title: "Create private Room", icon: .room, isDisabled: title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, action: create)
            } else {
                ForEach(rooms) { room in
                    RoomSummaryCard(room: room, routes: routes, share: { share($0, room.id) })
                }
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
    let routes: [RoomShareableRoute]
    let share: (RouteProjectID) -> Void

    var body: some View {
        SRCard(variant: .room, isTappable: false, accessibilityLabel: room.title) {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
                HStack {
                    SRIcon(.room, accessibility: .decorative)
                    Text(room.title).font(SRTokens.font(.title3))
                }
                Text("\(room.memberCount) private members")
                    .font(SRTokens.font(.caption))
                Text(challengeText)
                    .font(SRTokens.font(.caption))
                if !routes.isEmpty {
                    Text("Share a saved route")
                        .font(SRTokens.font(.bodyEmphasis))
                    ForEach(routes.prefix(3)) { route in
                        SRButton(
                            title: "\(route.shapeName) · \(Int(route.distanceMeters)) m",
                            icon: .share,
                            style: .secondary,
                            accessibilityHint: "Share this normalized route shape with the private Room",
                            action: { share(route.id) }
                        )
                    }
                    Text("Members choose their own map area; original route coordinates stay local.")
                        .font(SRTokens.font(.caption))
                }
                RoomSafetyActions()
            }
        }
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

private struct RoomSafetyActions: View {
    var body: some View {
        HStack(spacing: SRTokens.spacing(.two)) {
            SRBadge(kind: .reveal, title: "REVEAL", accessibilityLabel: "Blind reveal is controlled by Room state")
            SRBadge(kind: .privacy, title: "REPORT / BLOCK", accessibilityLabel: "Report and block require a private Room action")
        }
        .accessibilityHint("Results, reactions, reports, and blocks remain in the typed iCloud Room boundary")
    }
}
