import SwiftUI
import Observation
import AuthenticationServices
import UIKit
import MemberData
import DesignSystem

public enum FeatureAccountBoundary { public static let isBootstrap = false }
public struct AuthenticatedMember: Sendable { public let id: MemberID; public let method: MemberSignInMethod; public let suggestedName: String? }
@MainActor public protocol MemberAuthenticating: Sendable { func authenticate() async throws -> AuthenticatedMember }

/// Available only from an explicit button in test/demo mode; normal launches never pass through it.
@MainActor public struct ExplicitDemoAccountAuthenticator: MemberAuthenticating {
    public let enabled: Bool
    public init(enabled: Bool) { self.enabled = enabled }
    public func authenticate() async throws -> AuthenticatedMember { guard enabled else { throw MemberDataError.demoDisabled }; return .init(id: .init(rawValue: "demo.account.v1"), method: .demo, suggestedName: "Demo Runner") }
}

@MainActor public final class AppleSignInAuthenticator: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding, @unchecked Sendable, MemberAuthenticating {
    private var continuation: CheckedContinuation<AuthenticatedMember, Error>?
    public override init() {}
    public func authenticate() async throws -> AuthenticatedMember {
        try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            let request = ASAuthorizationAppleIDProvider().createRequest(); request.requestedScopes = [.fullName]
            let controller = ASAuthorizationController(authorizationRequests: [request]); controller.delegate = self; controller.presentationContextProvider = self; controller.performRequests()
        }
    }
    public func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        defer { continuation = nil }
        guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential else { continuation?.resume(throwing: MemberDataError.unavailable); return }
        let name = [credential.fullName?.givenName, credential.fullName?.familyName].compactMap { $0 }.joined(separator: " ")
        continuation?.resume(returning: .init(id: .init(rawValue: credential.user), method: .apple, suggestedName: name.isEmpty ? nil : name))
    }
    public func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) { defer { continuation = nil }; continuation?.resume(throwing: error) }
    public func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor { UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.windows.first(where: \.isKeyWindow) }.first ?? UIWindow() }
}

@MainActor @Observable public final class AccountViewModel {
    public enum State: Equatable { case restoring, signedOut, signedIn(MemberProfile), error(String), deletionRequested }
    public private(set) var state: State = .restoring
    public var displayName = ""
    private let service: MemberSessionService; private let apple: any MemberAuthenticating; private let demo: any MemberAuthenticating
    public init(service: MemberSessionService, apple: any MemberAuthenticating, demo: any MemberAuthenticating) { self.service = service; self.apple = apple; self.demo = demo }
    public func restore() async { do { if let profile = try await service.restore() { displayName = profile.displayName; state = .signedIn(profile) } else { displayName = ""; state = .signedOut } } catch { state = .error("Could not restore your member session.") } }
    public func signInWithApple() async { await signIn(apple) }
    public func signInWithDemo() async { await signIn(demo) }
    public func completeAppleAuthorization(_ result: Result<ASAuthorization, Error>) async {
        do {
            let authorization = try result.get(); guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential else { throw MemberDataError.unavailable }
            let name = [credential.fullName?.givenName, credential.fullName?.familyName].compactMap { $0 }.joined(separator: " ")
            let profile = try await service.establish(id: .init(rawValue: credential.user), method: .apple, suggestedName: name.isEmpty ? nil : name)
            displayName = profile.displayName; state = .signedIn(profile)
        } catch { state = .error("Sign in with Apple could not be completed.") }
    }
    public func saveDisplayName() async { guard case .signedIn(let profile) = state else { return }; do { let updated = try MemberProfile(id: profile.id, displayName: displayName, signInMethod: profile.signInMethod, createdAt: profile.createdAt); state = .signedIn(try await save(updated)) } catch { state = .error("Enter a display name between 1 and 40 characters.") } }
    public func signOut() async { await service.signOut(); state = .signedOut; displayName = "" }
    public func requestDeletion() async { guard case .signedIn(let profile) = state else { return }; do { try await service.requestDeletion(profile); state = .deletionRequested } catch { state = .error("Could not request account deletion.") } }
    private func signIn(_ authenticator: any MemberAuthenticating) async { do { let authenticated = try await authenticator.authenticate(); let profile = try await service.establish(id: authenticated.id, method: authenticated.method, suggestedName: authenticated.suggestedName); displayName = profile.displayName; state = .signedIn(profile) } catch MemberDataError.demoDisabled { state = .error("Demo sign-in is only available when explicitly enabled.") } catch { state = .error("Sign in with Apple could not be completed.") } }
    private func save(_ profile: MemberProfile) async throws -> MemberProfile { try await service.update(profile) }
}

public struct AccountProfileSection: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var model: AccountViewModel
    @State private var confirmDeletion = false
    private let demoEnabled: Bool
    public init(demoEnabled: Bool = ProcessInfo.processInfo.arguments.contains("-SRDemoAccount")) {
        let local = LocalMemberRepository(); let service = MemberSessionService(sessions: local, profiles: local)
        _model = State(initialValue: AccountViewModel(service: service, apple: AppleSignInAuthenticator(), demo: ExplicitDemoAccountAuthenticator(enabled: demoEnabled)))
        self.demoEnabled = demoEnabled
    }
    public init(viewModel: AccountViewModel, demoEnabled: Bool = ProcessInfo.processInfo.arguments.contains("-SRDemoAccount")) {
        _model = State(initialValue: viewModel)
        self.demoEnabled = demoEnabled
    }
    public var body: some View {
        SRCard(variant: .standard, isTappable: false, accessibilityLabel: "Member account") {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "person.2.wave.2.fill")
                        .foregroundStyle(SRTokens.color(.inkRoute, scheme: colorScheme))
                    Text("Your running circle").font(SRTokens.font(.title3))
                }
                content
            }
        }
        .task { await model.restore() }
    }
    @ViewBuilder private var content: some View { switch model.state {
    case .restoring: ProgressView("Restoring session")
    case .signedOut: VStack(alignment: .leading, spacing: 10) { Text("Create private rooms, keep a stable member identity, and add your route to the shared canvas.").foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme)); SignInWithAppleButton(.signIn, onRequest: { $0.requestedScopes = [.fullName] }, onCompletion: { result in Task { await model.completeAppleAuthorization(result) } }).signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black).frame(height: 50).clipShape(RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous)).accessibilityIdentifier("account.apple.signin"); if demoEnabled { SRButton(title: "Use Demo account", systemImage: "person.badge.key", style: .secondary, size: .regular, isLoading: false, isDisabled: false, accessibilityHint: "Available only in explicit demo mode") { Task { await model.signInWithDemo() } }.accessibilityIdentifier("account.demo.signin") } }
    case .signedIn(let profile): VStack(alignment: .leading, spacing: 10) { Text("Signed in as \(profile.displayName)").font(.headline); SRTextInput(title: "Display name", placeholder: "Your display name", systemImage: "person", text: $model.displayName); SRButton(title: "Save display name", systemImage: "checkmark", style: .primary, size: .regular, isLoading: false, isDisabled: false, accessibilityHint: "Save member display name") { Task { await model.saveDisplayName() } }; SRButton(title: "Sign out", systemImage: "rectangle.portrait.and.arrow.right", style: .tertiary, size: .regular, isLoading: false, isDisabled: false, accessibilityHint: "End this member session") { Task { await model.signOut() } }; if confirmDeletion { SRCard(variant: .warning, isTappable: false, accessibilityLabel: "Confirm account deletion") { VStack(alignment: .leading, spacing: 8) { Text("Request account deletion?").font(.headline); Text("This removes this device’s local profile and signs you out.").foregroundStyle(.secondary); HStack { SRChip(role: .action, title: "Cancel", systemImage: "xmark", isSelected: false, isDisabled: false, accessibilityHint: "Cancel deletion") { confirmDeletion = false }; SRChip(role: .action, title: "Request deletion", systemImage: "trash", isSelected: false, isDisabled: false, accessibilityHint: "Request deletion") { Task { await model.requestDeletion() }; confirmDeletion = false } } } } } else { SRButton(title: "Delete account", systemImage: "trash", style: .destructive, size: .regular, isLoading: false, isDisabled: false, accessibilityHint: "Request account deletion") { confirmDeletion = true } } }
    case .deletionRequested: Text("Account deletion request saved. You are signed out.")
    case .error(let message): SRStateView(model: try! SRStateViewModel(state: .error, title: "Account", message: message), retryTitle: "Retry", retryAction: { Task { await model.restore() } })
    } }
}

/// App composition can own one model and use this gate to prevent a signed-out production install from entering member-only content.
public struct AccountGateView<Content: View>: View {
    @State private var model: AccountViewModel
    @Environment(\.colorScheme) private var colorScheme
    private let demoEnabled: Bool
    private let content: (MemberProfile) -> Content
    public init(viewModel: AccountViewModel, demoEnabled: Bool = false, @ViewBuilder content: @escaping (MemberProfile) -> Content) { _model = State(initialValue: viewModel); self.demoEnabled = demoEnabled; self.content = content }
    public var body: some View {
        Group {
            if case .signedIn(let profile) = model.state {
                content(profile)
            } else {
                ZStack {
                    SRTokens.color(.backgroundCanvas, scheme: colorScheme).ignoresSafeArea()
                    AccountRouteBackdrop()
                    ScrollView {
                        VStack(alignment: .leading, spacing: SRTokens.spacing(.six)) {
                            VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                                HStack(spacing: SRTokens.spacing(.two)) {
                                    Image(systemName: "point.topleft.down.to.point.bottomright.curvepath.fill")
                                    Text("SHAPEROOM")
                                }
                                .font(SRTokens.font(.badge))
                                .foregroundStyle(SRTokens.color(.inkRoute, scheme: colorScheme))
                                Text("Run a shape.\nLeave it together.")
                                    .font(SRTokens.font(.display))
                                    .foregroundStyle(SRTokens.color(.textPrimary, scheme: colorScheme))
                                Text("Road-aware courses on your map, then a private collective log with the people you invited.")
                                    .font(SRTokens.font(.body))
                                    .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
                            }
                            HStack(spacing: SRTokens.spacing(.two)) {
                                SRBadge(kind: .privacy, title: "INVITE ONLY", accessibilityLabel: "Invitation only")
                                SRBadge(kind: .status, title: "GPS LOCAL", accessibilityLabel: "Original GPS stays local")
                                SRBadge(kind: .status, title: "MAPKIT", accessibilityLabel: "Apple MapKit routes")
                            }
                            AccountProfileSection(viewModel: model, demoEnabled: demoEnabled)
                        }
                        .frame(maxWidth: SRTokens.size(.contentMax), alignment: .leading)
                        .padding(.horizontal, SRTokens.spacing(.five))
                        .padding(.top, SRTokens.spacing(.twelve))
                        .padding(.bottom, SRTokens.spacing(.eight))
                    }
                }
                .accessibilityIdentifier("account.gate")
            }
        }
        .task { await model.restore() }
    }
}

private struct AccountRouteBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme
    var body: some View {
        GeometryReader { proxy in
            Path { path in
                let size = proxy.size
                path.move(to: CGPoint(x: -24, y: size.height * 0.16))
                path.addCurve(
                    to: CGPoint(x: size.width + 28, y: size.height * 0.56),
                    control1: CGPoint(x: size.width * 0.85, y: size.height * 0.02),
                    control2: CGPoint(x: size.width * 0.10, y: size.height * 0.70)
                )
            }
            .stroke(SRTokens.color(.inkRouteSecondary, scheme: colorScheme).opacity(0.30), style: StrokeStyle(lineWidth: 32, lineCap: .round))
            .blur(radius: 1)
            .accessibilityHidden(true)
        }
        .ignoresSafeArea()
    }
}
