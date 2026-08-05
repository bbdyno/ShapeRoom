import SwiftUI
import AppCore
import DesignSystem
import MemberData

public enum FeatureOnboardingBoundary { public static let isBootstrap = false }

public enum OnboardingStep: Int, CaseIterable, Sendable {
    case welcome
    case profile
    case privacy
}

/// Resumable local onboarding. It does not access location, HealthKit, iCloud, StoreKit,
/// notifications, photo libraries, or any authentication provider.
public struct OnboardingView: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var step: OnboardingStep = .welcome
    @State private var nickname = ""
    @State private var avatar: LocalAvatarStyle = .heart
    @State private var language: PreferredLanguage = .device
    @State private var visibility: ProfileVisibility = .localOnly
    @State private var isSaving = false
    @State private var errorMessage: String?

    private let profileService: LocalProfileService
    private let onCompleted: (LocalUserProfile) -> Void

    public init(profileService: LocalProfileService, onCompleted: @escaping (LocalUserProfile) -> Void) {
        self.profileService = profileService
        self.onCompleted = onCompleted
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.five)) {
                OnboardingHeader(step: step)
                switch step {
                case .welcome:
                    OnboardingWelcome(next: { step = .profile }, skip: { Task { await skip() } })
                case .profile:
                    OnboardingProfileForm(
                        nickname: $nickname,
                        avatar: $avatar,
                        language: $language,
                        next: { step = .privacy }
                    )
                case .privacy:
                    OnboardingPrivacyForm(
                        visibility: $visibility,
                        isSaving: isSaving,
                        complete: { Task { await complete() } },
                        back: { step = .profile }
                    )
                }
                if let errorMessage {
                    SRStateView(
                        model: try! SRStateViewModel(state: .error, title: "Could not save your local profile", message: errorMessage),
                        retryTitle: "Try again",
                        retryAction: { Task { await complete() } }
                    )
                }
            }
            .padding(SRTokens.spacing(.five))
            .frame(maxWidth: SRTokens.size(.contentMax), alignment: .leading)
        }
        .background(SRTokens.color(.backgroundCanvas, scheme: colorScheme).ignoresSafeArea())
        .accessibilityIdentifier("onboarding.local")
    }

    @MainActor
    private func skip() async {
        isSaving = true
        defer { isSaving = false }
        do { onCompleted(try await profileService.skip()) }
        catch { errorMessage = "Your local profile could not be saved." }
    }

    @MainActor
    private func complete() async {
        isSaving = true
        defer { isSaving = false }
        do {
            onCompleted(try await profileService.complete(
                nickname: nickname,
                avatarStyle: avatar,
                preferredLanguage: language,
                visibility: visibility
            ))
        } catch LocalProfileError.invalidNickname {
            errorMessage = "Choose a nickname between 1 and 24 characters."
        } catch {
            errorMessage = "Your local profile could not be saved."
        }
    }
}

private struct OnboardingHeader: View {
    let step: OnboardingStep

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
            Text("SHAPEROOM")
                .font(SRTokens.font(.badge))
            Text("Make a route. Keep the original data yours.")
                .font(SRTokens.font(.display))
            Text("Step \(step.rawValue + 1) of \(OnboardingStep.allCases.count)")
                .font(SRTokens.font(.caption))
        }
        .accessibilityAddTraits(.isHeader)
    }
}

private struct OnboardingWelcome: View {
    let next: () -> Void
    let skip: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.four)) {
            SRCard(variant: .privacy, isTappable: false, accessibilityLabel: "Local first privacy") {
                VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                    SRIcon(.privacyLocal, accessibility: .decorative)
                    Text("Start locally")
                        .font(SRTokens.font(.title2))
                    Text("You can make routes and keep results on this iPhone. Private Rooms are optional and use iCloud only when you choose them.")
                        .font(SRTokens.font(.body))
                }
            }
            SRButton(title: SRStrings.text("continue"), icon: .routeCreate, size: .large, action: next)
            SRButton(title: SRStrings.text("skip"), icon: .shapeInitials, style: .tertiary, action: skip)
        }
    }
}

private struct OnboardingProfileForm: View {
    @Binding var nickname: String
    @Binding var avatar: LocalAvatarStyle
    @Binding var language: PreferredLanguage
    let next: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.four)) {
            Text("Your local profile")
                .font(SRTokens.font(.title2))
            VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
                Text("Nickname").font(SRTokens.font(.caption))
                TextField("How should ShapeRoom address you?", text: $nickname)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("onboarding.nickname")
            }
            Picker("Avatar", selection: $avatar) {
                ForEach(LocalAvatarStyle.allCases, id: \.rawValue) { style in
                    Text(style.rawValue.capitalized).tag(style)
                }
            }
            .pickerStyle(.menu)
            Picker("Language", selection: $language) {
                Text("Use device language").tag(PreferredLanguage.device)
                Text("한국어").tag(PreferredLanguage.korean)
                Text("English").tag(PreferredLanguage.english)
            }
            .pickerStyle(.menu)
            SRButton(title: SRStrings.text("continue"), icon: .routeCreate, isDisabled: nickname.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, action: next)
        }
    }
}

private struct OnboardingPrivacyForm: View {
    @Binding var visibility: ProfileVisibility
    let isSaving: Bool
    let complete: () -> Void
    let back: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.four)) {
            Text("Choose the room profile boundary")
                .font(SRTokens.font(.title2))
            Picker("Visibility", selection: $visibility) {
                Text("Only on this iPhone").tag(ProfileVisibility.localOnly)
                Text("Share nickname and avatar with room members when you join a room").tag(ProfileVisibility.roomMembers)
            }
            .pickerStyle(.inline)
            SRPrivacyLabel(
                kind: .localOnly,
                title: "Original routes stay local",
                message: "A Room can receive only the small profile projection you explicitly allow. It never receives original GPS or imported workout data.",
                accessibilityHint: "No system permission is requested on this screen"
            )
            SRButton(title: "Finish local setup", icon: .success, size: .large, isLoading: isSaving, action: complete)
            SRButton(title: "Back", icon: .retry, style: .tertiary, isDisabled: isSaving, action: back)
        }
    }
}
