import SwiftUI

public struct SRButton: View {
    private let title: String
    private let systemImage: String?
    private let style: SRButtonStyle
    private let size: SRControlSize
    private let isLoading: Bool
    private let isDisabled: Bool
    private let accessibilityHintText: String
    private let action: () -> Void

    public init(
        title: String,
        systemImage: String? = nil,
        style: SRButtonStyle = .primary,
        size: SRControlSize = .regular,
        isLoading: Bool = false,
        isDisabled: Bool = false,
        accessibilityHint: String = "",
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.style = style
        self.size = size
        self.isLoading = isLoading
        self.isDisabled = isDisabled
        self.accessibilityHintText = accessibilityHint
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            SRButtonLabel(
                title: title,
                systemImage: systemImage,
                isLoading: isLoading
            )
        }
        .buttonStyle(SRButtonAppearance(style: style, size: size, isDisabled: isDisabled))
        .disabled(isDisabled || isLoading)
        .accessibilityLabel(title)
        .accessibilityHint(accessibilityHintText)
        .accessibilityValue(accessibilityValue)
    }

    private var accessibilityValue: String {
        if isLoading { return "Loading" }
        if isDisabled { return "Unavailable" }
        return "Ready"
    }
}

private struct SRButtonLabel: View {
    let title: String
    let systemImage: String?
    let isLoading: Bool

    var body: some View {
        HStack(spacing: SRTokens.spacing(.two)) {
            if isLoading {
                ProgressView()
                    .controlSize(.small)
            } else if let systemImage {
                Image(systemName: systemImage)
                    .accessibilityHidden(true)
            }

            Text(title)
                .multilineTextAlignment(.center)
        }
        .font(SRTokens.font(.button))
        .frame(maxWidth: .infinity)
    }
}

private struct SRButtonAppearance: ButtonStyle {
    let style: SRButtonStyle
    let size: SRControlSize
    let isDisabled: Bool
    @Environment(\.colorScheme) private var colorScheme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(foreground)
            .padding(.horizontal, SRTokens.spacing(.four))
            .frame(minHeight: controlHeight)
            .background(background(isPressed: configuration.isPressed), in: shape)
            .overlay {
                shape.stroke(border, lineWidth: style == .tertiary ? 1 : 0)
            }
            .opacity(isDisabled ? 0.55 : 1)
            .contentShape(shape)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous)
    }

    private var controlHeight: CGFloat {
        size == .large ? SRTokens.size(.buttonLarge) : SRTokens.size(.buttonRegular)
    }

    private var foreground: Color {
        switch style {
        case .primary, .destructive:
            SRTokens.color(.textInverse, scheme: colorScheme)
        case .secondary, .tertiary:
            SRTokens.color(.textPrimary, scheme: colorScheme)
        }
    }

    private var border: Color {
        style == .tertiary
            ? SRTokens.color(.borderStrong, scheme: colorScheme)
            : .clear
    }

    private func background(isPressed: Bool) -> Color {
        switch style {
        case .primary:
            return SRTokens.color(isPressed ? .inkRoutePressed : .inkRoute, scheme: colorScheme)
        case .secondary:
            return SRTokens.color(.surfaceSecondary, scheme: colorScheme)
        case .tertiary:
            return .clear
        case .destructive:
            return SRTokens.color(.semanticCritical, scheme: colorScheme)
        }
    }
}

public struct SRCard<Content: View>: View {
    private let variant: SRCardVariant
    private let isTappable: Bool
    private let accessibilityLabelText: String
    private let action: (() -> Void)?
    private let content: Content

    public init(
        variant: SRCardVariant,
        isTappable: Bool,
        accessibilityLabel: String,
        @ViewBuilder content: () -> Content
    ) {
        self.variant = variant
        self.isTappable = isTappable
        self.accessibilityLabelText = accessibilityLabel
        self.action = nil
        self.content = content()
    }

    public init(
        variant: SRCardVariant,
        accessibilityLabel: String,
        action: @escaping () -> Void,
        @ViewBuilder content: () -> Content
    ) {
        self.variant = variant
        self.isTappable = true
        self.accessibilityLabelText = accessibilityLabel
        self.action = action
        self.content = content()
    }

    public var body: some View {
        if let action {
            Button(action: action) {
                SRCardSurface(variant: variant, content: content)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(accessibilityLabelText)
            .accessibilityAddTraits(.isButton)
        } else {
            SRCardSurface(variant: variant, content: content)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(accessibilityLabelText)
                .accessibilityAddTraits(isTappable ? .isButton : [])
        }
    }
}

private struct SRCardSurface<Content: View>: View {
    let variant: SRCardVariant
    let content: Content
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        content
            .padding(SRTokens.spacing(.five))
            .frame(maxWidth: SRTokens.size(.contentMax), alignment: .leading)
            .background(fill, in: shape)
            .overlay {
                shape.stroke(border, lineWidth: variant == .selected ? 3 : 1)
            }
            .shadow(
                color: colorScheme == .dark ? .clear : Color.black.opacity(0.08),
                radius: 8,
                y: 2
            )
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: SRTokens.radius(.card), style: .continuous)
    }

    private var fill: Color {
        variant == .privacy
            ? SRTokens.color(.surfacePrivacy, scheme: colorScheme)
            : SRTokens.color(.surfacePrimary, scheme: colorScheme)
    }

    private var border: Color {
        switch variant {
        case .selected:
            SRTokens.color(.focus, scheme: colorScheme)
        case .warning:
            SRTokens.color(.semanticWarning, scheme: colorScheme)
        case .standard, .privacy:
            SRTokens.color(.borderSubtle, scheme: colorScheme)
        }
    }
}

public struct SRBadge: View {
    private let kind: SRBadgeKind
    private let title: String
    private let accessibilityLabelText: String
    @Environment(\.colorScheme) private var colorScheme

    public init(kind: SRBadgeKind, title: String, accessibilityLabel: String) {
        self.kind = kind
        self.title = title
        self.accessibilityLabelText = accessibilityLabel
    }

    public var body: some View {
        Text(title)
            .font(SRTokens.font(.badge))
            .padding(.horizontal, SRTokens.spacing(.two))
            .padding(.vertical, SRTokens.spacing(.one))
            .foregroundStyle(color)
            .background(color.opacity(0.14), in: Capsule())
            .accessibilityLabel(accessibilityLabelText)
    }

    private var color: Color {
        switch kind {
        case .demo: SRTokens.color(.semanticInfo, scheme: colorScheme)
        case .pro: SRTokens.color(.inkRouteVisited, scheme: colorScheme)
        case .privacy: SRTokens.color(.inkRoute, scheme: colorScheme)
        case .offline: SRTokens.color(.semanticWarning, scheme: colorScheme)
        case .status: SRTokens.color(.textSecondary, scheme: colorScheme)
        }
    }
}

public struct SRChip: View {
    private let role: SRChipRole
    private let title: String
    private let systemImage: String?
    private let isSelected: Bool
    private let isDisabled: Bool
    private let accessibilityHintText: String
    private let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    public init(
        role: SRChipRole,
        title: String,
        systemImage: String?,
        isSelected: Bool,
        isDisabled: Bool,
        accessibilityHint: String,
        action: @escaping () -> Void
    ) {
        self.role = role
        self.title = title
        self.systemImage = systemImage
        self.isSelected = isSelected
        self.isDisabled = isDisabled
        self.accessibilityHintText = accessibilityHint
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: SRTokens.spacing(.one)) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .accessibilityHidden(true)
                }
                Text(title)
                if role == .action, systemImage == nil {
                    Image(systemName: "chevron.right")
                        .imageScale(.small)
                        .accessibilityHidden(true)
                }
            }
            .font(SRTokens.font(.callout))
            .padding(.horizontal, SRTokens.spacing(.three))
            .frame(minHeight: SRTokens.size(.hitMinimum))
        }
        .buttonStyle(.plain)
        .foregroundStyle(SRTokens.color(.textPrimary, scheme: colorScheme))
        .background(fill, in: Capsule())
        .overlay {
            Capsule().stroke(border, lineWidth: isSelected ? 3 : 1)
        }
        .opacity(isDisabled ? 0.55 : 1)
        .disabled(isDisabled)
        .accessibilityLabel(title)
        .accessibilityHint(accessibilityHintText)
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
        .accessibilityAddTraits(role == .selectable && isSelected ? .isSelected : [])
    }

    private var fill: Color {
        isSelected
            ? SRTokens.color(.surfacePrivacy, scheme: colorScheme)
            : SRTokens.color(.surfaceSecondary, scheme: colorScheme)
    }

    private var border: Color {
        isSelected
            ? SRTokens.color(.focus, scheme: colorScheme)
            : SRTokens.color(.borderSubtle, scheme: colorScheme)
    }
}

public struct SRQuotaMeter: View {
    private let model: SRQuotaMeterModel
    private let state: SRPresentationState
    private let accessibilityLabelText: String
    private let accessibilityHintText: String
    @Environment(\.colorScheme) private var colorScheme

    public init(
        model: SRQuotaMeterModel,
        state: SRPresentationState,
        accessibilityLabel: String,
        accessibilityHint: String
    ) {
        self.model = model
        self.state = state
        self.accessibilityLabelText = accessibilityLabel
        self.accessibilityHintText = accessibilityHint
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    valueText
                    Spacer(minLength: SRTokens.spacing(.two))
                    statusText
                }
                VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) {
                    valueText
                    statusText
                }
            }

            if let limit = model.limit {
                ProgressView(value: Double(model.remaining), total: Double(max(limit, 1)))
                    .tint(progressColor)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabelText)
        .accessibilityValue(model.valueText)
        .accessibilityHint(accessibilityHintText)
    }

    private var valueText: some View {
        Text(model.valueText)
            .font(SRTokens.font(.bodyEmphasis))
    }

    private var statusText: some View {
        Text(statusTitle)
            .font(SRTokens.font(.caption))
            .foregroundStyle(statusColor)
    }

    private var statusTitle: String {
        switch state {
        case .restricted, .offline:
            "Unavailable"
        case .error:
            "Error"
        default:
            model.remaining == 0 ? "Exhausted" : "Remaining"
        }
    }

    private var statusColor: Color {
        switch state {
        case .error:
            SRTokens.color(.semanticCritical, scheme: colorScheme)
        case .restricted, .offline:
            SRTokens.color(.semanticWarning, scheme: colorScheme)
        default:
            model.remaining == 0
                ? SRTokens.color(.semanticWarning, scheme: colorScheme)
                : SRTokens.color(.textSecondary, scheme: colorScheme)
        }
    }

    private var progressColor: Color {
        model.remaining == 0 || state == .restricted || state == .offline
            ? SRTokens.color(.semanticWarning, scheme: colorScheme)
            : SRTokens.color(.inkRoute, scheme: colorScheme)
    }
}

public struct SRRoutePreview: View {
    private let model: SRRoutePreviewModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    public init(model: SRRoutePreviewModel) {
        self.model = model
    }

    public var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .bottomLeading) {
                RoundedRectangle(cornerRadius: SRTokens.radius(.card), style: .continuous)
                    .fill(SRTokens.color(.surfaceSecondary, scheme: colorScheme))

                if model.state == .content {
                    SRRouteCanvas(
                        points: model.points,
                        style: model.style,
                        increasedContrast: colorSchemeContrast == .increased,
                        colorScheme: colorScheme,
                        size: geometry.size
                    )
                    .padding(SRTokens.spacing(.four))
                    .transition(.opacity)

                    SRRouteStyleLabel(style: model.style)
                        .padding(SRTokens.spacing(.two))
                } else {
                    SRRouteStatus(state: model.state)
                }
            }
        }
        .frame(minHeight: 160)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.accessibilitySummary)
        .accessibilityValue("\(routeStyleTitle), \(stateTitle)")
        .accessibilityHint("Route preview")
        .animation(SRTokens.animation(.routeReveal, reduceMotion: reduceMotion), value: model.points)
    }

    private var routeStyleTitle: String {
        switch model.style {
        case .normalized: "Normalized route"
        case .planned: "Planned route"
        case .candidate: "Candidate route"
        case .visited: "Visited route"
        case .offRoute: "Off-route connector"
        }
    }

    private var stateTitle: String {
        switch model.state {
        case .loading: "Loading"
        case .empty: "Empty"
        case .error: "Unavailable"
        case .content: "Content"
        case .idle: "Idle"
        case .offline: "Offline"
        case .restricted: "Restricted"
        case .success: "Success"
        }
    }
}

private struct SRRouteCanvas: View {
    let points: [SRNormalizedPreviewPoint]
    let style: SRRouteStyle
    let increasedContrast: Bool
    let colorScheme: ColorScheme
    let size: CGSize

    var body: some View {
        ZStack {
            Path { path in
                guard let first = points.first else { return }
                path.move(to: point(first))
                for previewPoint in points.dropFirst() {
                    path.addLine(to: point(previewPoint))
                }
            }
            .stroke(
                routeColor,
                style: StrokeStyle(
                    lineWidth: SRTokens.routeWidth(style, increasedContrast: increasedContrast),
                    lineCap: .round,
                    lineJoin: .round,
                    dash: SRTokens.routeDash(style)
                )
            )

            if let first = points.first {
                Circle()
                    .fill(SRTokens.color(.surfacePrimary, scheme: colorScheme))
                    .overlay(Circle().stroke(routeColor, lineWidth: 2))
                    .frame(width: 12, height: 12)
                    .position(point(first))
            }

            if let last = points.last {
                Circle()
                    .fill(routeColor)
                    .frame(width: 18, height: 18)
                    .position(point(last))
            }
        }
    }

    private func point(_ previewPoint: SRNormalizedPreviewPoint) -> CGPoint {
        CGPoint(x: previewPoint.x * size.width, y: previewPoint.y * size.height)
    }

    private var routeColor: Color {
        switch style {
        case .visited: SRTokens.color(.inkRouteVisited, scheme: colorScheme)
        case .candidate: SRTokens.color(.inkRouteSecondary, scheme: colorScheme)
        case .offRoute: SRTokens.color(.semanticWarning, scheme: colorScheme)
        case .normalized, .planned: SRTokens.color(.inkRoute, scheme: colorScheme)
        }
    }
}

private struct SRRouteStyleLabel: View {
    let style: SRRouteStyle

    var body: some View {
        Label(title, systemImage: symbol)
            .font(SRTokens.font(.caption))
            .padding(.horizontal, SRTokens.spacing(.two))
            .padding(.vertical, SRTokens.spacing(.one))
            .background(.thinMaterial, in: Capsule())
            .accessibilityHidden(true)
    }

    private var title: String {
        switch style {
        case .normalized: "Normalized"
        case .planned: "Planned"
        case .candidate: "Candidate"
        case .visited: "Visited"
        case .offRoute: "Off route"
        }
    }

    private var symbol: String {
        style == .offRoute ? "exclamationmark.triangle" : "point.3.connected.trianglepath.dotted"
    }
}

private struct SRRouteStatus: View {
    let state: SRPresentationState
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Label(title, systemImage: symbol)
            .font(SRTokens.font(.callout))
            .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
    }

    private var title: String {
        switch state {
        case .loading: "Loading route"
        case .error: "Route unavailable"
        case .empty: "No route"
        case .offline: "Route unavailable offline"
        case .restricted: "Route preview restricted"
        default: "Route preview"
        }
    }

    private var symbol: String {
        state == .error || state == .offline ? "exclamationmark.triangle" : "point.3.connected.trianglepath.dotted"
    }
}

public struct SRRoomAvatar: View {
    private let kind: SRAvatarKind
    private let initials: String
    private let localImage: Image?
    private let size: SRSizeToken
    private let accessibilityLabelText: String
    @Environment(\.colorScheme) private var colorScheme

    public init(kind: SRAvatarKind, initials: String, localImage: Image?, size: SRSizeToken, accessibilityLabel: String) {
        self.kind = kind
        self.initials = initials
        self.localImage = localImage
        self.size = size
        self.accessibilityLabelText = accessibilityLabel
    }

    public var body: some View {
        ZStack {
            Circle().fill(SRTokens.color(.surfaceSecondary, scheme: colorScheme))
            avatarContent
        }
        .frame(width: SRTokens.size(size), height: SRTokens.size(size))
        .clipShape(Circle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabelText)
    }

    @ViewBuilder
    private var avatarContent: some View {
        switch kind {
        case .localImage:
            if let localImage {
                localImage
                    .resizable()
                    .scaledToFill()
            } else {
                placeholder
            }
        case .initials:
            Text(initials)
                .font(SRTokens.font(.caption))
                .foregroundStyle(SRTokens.color(.textPrimary, scheme: colorScheme))
        case .placeholder:
            placeholder
        case .blocked:
            Image(systemName: "hand.raised.fill")
                .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
        }
    }

    private var placeholder: some View {
        Image(systemName: "person.fill.questionmark")
            .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
    }
}

public struct SRChallengeCard: View {
    private let model: SRChallengeCardModel
    private let accessibilityLabelText: String
    private let action: () -> Void

    public init(model: SRChallengeCardModel, accessibilityLabel: String, action: @escaping () -> Void) {
        self.model = model
        self.accessibilityLabelText = accessibilityLabel
        self.action = action
    }

    public var body: some View {
        SRCard(variant: .standard, isTappable: false, accessibilityLabel: accessibilityLabelText) {
            SRChallengeCardContent(model: model, action: action)
        }
    }
}

private struct SRChallengeCardContent: View {
    let model: SRChallengeCardModel
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
            Text(model.title)
                .font(SRTokens.font(.title3))
            Text(model.shapeSummary)
                .font(SRTokens.font(.body))
            Text(model.timeWindow)
                .font(SRTokens.font(.caption))
            SRBadge(kind: .status, title: model.stateLabel, accessibilityLabel: model.stateLabel)
            SRButton(
                title: model.primaryActionLabel,
                systemImage: nil,
                style: .secondary,
                size: .regular,
                isLoading: false,
                isDisabled: false,
                accessibilityHint: model.primaryActionLabel,
                action: action
            )
        }
    }
}

public struct SRStateView: View {
    private let model: SRStateViewModel
    private let retryTitle: String?
    private let retryAction: (() -> Void)?
    @Environment(\.colorScheme) private var colorScheme

    public init(model: SRStateViewModel, retryTitle: String?, retryAction: (() -> Void)?) {
        self.model = model
        self.retryTitle = retryTitle
        self.retryAction = retryAction
    }

    public var body: some View {
        VStack(spacing: SRTokens.spacing(.three)) {
            SRStateMessage(model: model, symbol: symbol, symbolColor: symbolColor)
            if let retryTitle, let retryAction {
                SRButton(
                    title: retryTitle,
                    systemImage: "arrow.clockwise",
                    style: .secondary,
                    size: .regular,
                    isLoading: false,
                    isDisabled: false,
                    accessibilityHint: retryTitle,
                    action: retryAction
                )
            }
        }
        .frame(maxWidth: SRTokens.size(.contentMax))
    }

    private var symbol: String {
        switch model.state {
        case .loading: "hourglass"
        case .empty: "tray"
        case .offline: "wifi.slash"
        case .restricted: "lock"
        case .error: "exclamationmark.triangle"
        case .success: "checkmark.circle"
        case .content, .idle: "info.circle"
        }
    }

    private var symbolColor: Color {
        switch model.state {
        case .error: SRTokens.color(.semanticCritical, scheme: colorScheme)
        case .offline, .restricted: SRTokens.color(.semanticWarning, scheme: colorScheme)
        case .success: SRTokens.color(.semanticSuccess, scheme: colorScheme)
        default: SRTokens.color(.semanticInfo, scheme: colorScheme)
        }
    }
}

private struct SRStateMessage: View {
    let model: SRStateViewModel
    let symbol: String
    let symbolColor: Color
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: SRTokens.spacing(.three)) {
            Image(systemName: symbol)
                .font(.system(size: SRTokens.size(.iconLarge)))
                .foregroundStyle(symbolColor)
                .accessibilityHidden(true)
            Text(model.title)
                .font(SRTokens.font(.title3))
                .multilineTextAlignment(.center)
            Text(model.message)
                .font(SRTokens.font(.body))
                .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
                .multilineTextAlignment(.center)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(model.title)
        .accessibilityValue(model.message)
    }
}

public struct SRPrivacyLabel: View {
    private let kind: SRPrivacyKind
    private let title: String
    private let message: String
    private let accessibilityHintText: String
    @Environment(\.colorScheme) private var colorScheme

    public init(kind: SRPrivacyKind, title: String, message: String, accessibilityHint: String) {
        self.kind = kind
        self.title = title
        self.message = message
        self.accessibilityHintText = accessibilityHint
    }

    public var body: some View {
        Label {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) {
                Text(title).font(SRTokens.font(.bodyEmphasis))
                Text(message).font(SRTokens.font(.caption))
            }
        } icon: {
            Image(systemName: symbol)
                .accessibilityHidden(true)
        }
        .padding(SRTokens.spacing(.three))
        .foregroundStyle(SRTokens.color(.textPrimary, scheme: colorScheme))
        .background(
            SRTokens.color(.surfacePrivacy, scheme: colorScheme),
            in: RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
        .accessibilityValue(message)
        .accessibilityHint(accessibilityHintText)
    }

    private var symbol: String {
        switch kind {
        case .localOnly: "iphone.lock"
        case .normalizedShare: "point.3.connected.trianglepath.dotted"
        case .permissionPrimer: "location.shield"
        }
    }
}

public struct SRScoreView: View {
    private let model: SRScoreModel
    private let accessibilityLabelText: String
    private let accessibilityHintText: String
    @Environment(\.colorScheme) private var colorScheme

    public init(model: SRScoreModel, accessibilityLabel: String, accessibilityHint: String) {
        self.model = model
        self.accessibilityLabelText = accessibilityLabel
        self.accessibilityHintText = accessibilityHint
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) {
            Text(model.label)
                .font(SRTokens.font(.caption))
            Text(model.value, format: .number.precision(.fractionLength(0)))
                .font(SRTokens.font(.metricSecondary))
            ProgressView(value: model.value, total: 100)
                .tint(SRTokens.color(.inkRoute, scheme: colorScheme))
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabelText)
        .accessibilityValue("\(model.value.formatted(.number.precision(.fractionLength(0)))) out of 100")
        .accessibilityHint(accessibilityHintText)
    }
}
