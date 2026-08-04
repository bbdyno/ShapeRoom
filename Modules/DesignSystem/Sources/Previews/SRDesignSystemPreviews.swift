import SwiftUI

#Preview("Route canvas") {
    SRPreviewGallery()
        .padding()
        .background(SRTokens.color(.backgroundCanvas, scheme: .light))
}

#Preview("Route canvas dark") {
    SRPreviewGallery()
        .padding()
        .background(SRTokens.color(.backgroundCanvas, scheme: .dark))
        .preferredColorScheme(.dark)
}

#Preview("Accessibility") {
    SRPreviewGallery()
        .padding()
        .dynamicTypeSize(.accessibility3)
}

#Preview("Reduce Motion") {
    SRPreviewGallery()
        .padding()
        .environment(\._accessibilityReduceMotion, true)
}

private struct SRPreviewGallery: View {
    private let routeModel = try! SRRoutePreviewModel(
        style: .planned,
        state: .content,
        points: [
            try! SRNormalizedPreviewPoint(x: 0.12, y: 0.64),
            try! SRNormalizedPreviewPoint(x: 0.34, y: 0.24),
            try! SRNormalizedPreviewPoint(x: 0.58, y: 0.72),
            try! SRNormalizedPreviewPoint(x: 0.84, y: 0.30)
        ],
        accessibilitySummary: "Planned normalized route"
    )
    private let quota = try! SRQuotaMeterModel(remaining: 2, limit: 3, valueText: "2 of 3 routes remaining")
    private let score = try! SRScoreModel(value: 87, label: "Shape score")
    private let challenge = try! SRChallengeCardModel(
        title: "Weekend heart",
        shapeSummary: "A calm heart-shaped loop",
        timeWindow: "Ends Sunday",
        stateLabel: "Active",
        primaryActionLabel: "View route"
    )

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.six)) {
                SRPreviewSection(title: "Route canvas") {
                    SRRoutePreview(model: routeModel)
                }

                SRPreviewSection(title: "Current decision") {
                    SRCard(variant: .selected, accessibilityLabel: "Selected route project", action: {}) {
                        VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                            Text("Morning shape")
                                .font(SRTokens.font(.title3))
                            SRQuotaMeter(model: quota, state: .content, accessibilityLabel: "Route quota", accessibilityHint: "Two routes remain")
                            SRScoreView(model: score, accessibilityLabel: "Shape score", accessibilityHint: "Score out of 100")
                            SRButton(title: "Start route", systemImage: "figure.run", style: .primary, size: .large, isLoading: false, isDisabled: false, accessibilityHint: "Starts the selected route", action: {})
                        }
                    }
                }

                SRPreviewSection(title: "Room mission") {
                    SRChallengeCard(model: challenge, accessibilityLabel: "Weekend heart challenge", action: {})
                }

                SRPreviewSection(title: "Privacy") {
                    SRPrivacyLabel(kind: .localOnly, title: "Only on this iPhone", message: "Your route stays local until you choose to share a normalized shape.", accessibilityHint: "Privacy information")
                }

                SRPreviewSection(title: "Import-first states") {
                    SRImportFirstPreview(score: score)
                }
            }
        }
    }
}

private struct SRImportFirstPreview: View {
    let score: SRScoreModel

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
            SRCard(variant: .privacy, isTappable: false, accessibilityLabel: "Health permission primer") {
                VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
                    SRBadge(kind: .privacy, title: "Health data", accessibilityLabel: "Health data privacy")
                    Text("Choose how to add a workout")
                        .font(SRTokens.font(.title3))
                    Text("Import a workout or continue with a guide-only route. You decide before any sharing.")
                        .font(SRTokens.font(.body))
                    SRPrivacyLabel(kind: .permissionPrimer, title: "Health access is optional", message: "Permission helps import your selected workout only.", accessibilityHint: "Health permission information")
                }
            }

            SRCard(variant: .warning, isTappable: false, accessibilityLabel: "Route availability warning") {
                VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
                    SRBadge(kind: .offline, title: "Guide only", accessibilityLabel: "Guide-only route")
                    Text("Route geometry is unavailable")
                        .font(SRTokens.font(.bodyEmphasis))
                    Text("Continue with a route cue, or choose another imported workout.")
                        .font(SRTokens.font(.caption))
                    SRScoreView(model: score, accessibilityLabel: "Match confidence", accessibilityHint: "Confidence band, not a ranking")
                }
            }

            SRStateView(
                model: try! SRStateViewModel(
                    state: .restricted,
                    title: "Group recap is hidden",
                    message: "The recap appears after the agreed reveal, with only the selected privacy filter."
                ),
                retryTitle: nil,
                retryAction: nil
            )
        }
    }
}

private struct SRPreviewSection<Content: View>: View {
    let title: String
    let content: Content

    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
            Text(title)
                .font(SRTokens.font(.title2))
            content
        }
    }
}
