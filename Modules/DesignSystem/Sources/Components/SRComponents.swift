import SwiftUI

public struct SRButton: View {
    private let title: String
    private let icon: SRIconName?
    private let style: SRButtonStyle
    private let size: SRControlSize
    private let isLoading: Bool
    private let isDisabled: Bool
    private let accessibilityHintText: String
    private let action: () -> Void

    public init(
        title: String,
        icon: SRIconName? = nil,
        style: SRButtonStyle = .primary,
        size: SRControlSize = .regular,
        isLoading: Bool = false,
        isDisabled: Bool = false,
        accessibilityHint: String = "",
        action: @escaping () -> Void
    ) {
        self.title = title
        self.icon = icon
        self.style = style
        self.size = size
        self.isLoading = isLoading
        self.isDisabled = isDisabled
        self.accessibilityHintText = accessibilityHint
        self.action = action
    }

    /// Compatibility bridge for historical feature code. It maps only known aliases to custom artwork.
    @available(*, deprecated, message: "Use icon: SRIconName?.")
    public init(
        title: String,
        `systemImage`: String? = nil,
        style: SRButtonStyle = .primary,
        size: SRControlSize = .regular,
        isLoading: Bool = false,
        isDisabled: Bool = false,
        accessibilityHint: String = "",
        action: @escaping () -> Void
    ) {
        self.init(
            title: title,
            icon: systemImage.flatMap(SRIconName.legacy),
            style: style,
            size: size,
            isLoading: isLoading,
            isDisabled: isDisabled,
            accessibilityHint: accessibilityHint,
            action: action
        )
    }

    public var body: some View {
        Button(action: action) {
            SRButtonLabel(title: title, icon: icon, isLoading: isLoading)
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
    let icon: SRIconName?
    let isLoading: Bool

    var body: some View {
        HStack(spacing: SRTokens.spacing(.two)) {
            if isLoading {
                ProgressView().controlSize(.small).accessibilityHidden(true)
            } else if let icon {
                SRIcon(icon, size: .iconSmall, accessibility: .decorative)
            }
            Text(title)
                .multilineTextAlignment(.center)
                .lineLimit(nil)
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(foreground)
            .padding(.horizontal, SRTokens.spacing(.four))
            .frame(minHeight: controlHeight)
            .background(background(isPressed: configuration.isPressed), in: shape)
            .overlay { shape.stroke(border, lineWidth: style == .tertiary ? 1 : 0) }
            .opacity(isDisabled ? 0.55 : 1)
            .contentShape(shape)
            .animation(SRTokens.animation(.quick, reduceMotion: reduceMotion), value: configuration.isPressed)
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous) }
    private var controlHeight: CGFloat { size == .large ? SRTokens.size(.buttonLarge) : SRTokens.size(.buttonRegular) }

    private var foreground: Color {
        switch style {
        case .primary, .destructive: return SRTokens.color(.textInverse, scheme: colorScheme)
        case .secondary, .tertiary: return SRTokens.color(.textPrimary, scheme: colorScheme)
        }
    }

    private var border: Color { style == .tertiary ? SRTokens.color(.borderStrong, scheme: colorScheme) : .clear }

    private func background(isPressed: Bool) -> Color {
        switch style {
        case .primary: return SRTokens.color(isPressed ? .routeAlternative : .routePrimary, scheme: colorScheme)
        case .secondary: return SRTokens.color(.surfaceRaised, scheme: colorScheme)
        case .tertiary: return .clear
        case .destructive: return SRTokens.color(.statusCritical, scheme: colorScheme)
        }
    }
}

public struct SRCard<Content: View>: View {
    private let variant: SRCardVariant
    private let isTappable: Bool
    private let accessibilityLabelText: String
    private let action: (() -> Void)?
    private let content: Content

    public init(variant: SRCardVariant, isTappable: Bool, accessibilityLabel: String, @ViewBuilder content: () -> Content) {
        self.variant = variant
        self.isTappable = isTappable
        self.accessibilityLabelText = accessibilityLabel
        self.action = nil
        self.content = content()
    }

    public init(variant: SRCardVariant, accessibilityLabel: String, action: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.variant = variant
        self.isTappable = true
        self.accessibilityLabelText = accessibilityLabel
        self.action = action
        self.content = content()
    }

    public var body: some View {
        if let action {
            Button(action: action) { SRCardSurface(variant: variant, content: content) }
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
        SRSurfaceChrome(cornerRadius: .card) {
            content
                .padding(SRTokens.spacing(.five))
                .frame(maxWidth: SRTokens.size(.contentMax), alignment: .leading)
                .background(fill, in: RoundedRectangle(cornerRadius: SRTokens.radius(.card), style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: SRTokens.radius(.card), style: .continuous).stroke(border, lineWidth: variant == .selected ? 3 : 1) }
        }
    }

    private var fill: Color {
        switch variant {
        case .privacy: return SRTokens.color(.surfacePrivacy, scheme: colorScheme)
        default: return SRTokens.color(.surfaceBase, scheme: colorScheme)
        }
    }

    private var border: Color {
        switch variant {
        case .selected: return SRTokens.color(.borderFocus, scheme: colorScheme)
        case .warning: return SRTokens.color(.statusWarning, scheme: colorScheme)
        case .room, .route, .result, .standard, .privacy: return SRTokens.color(.borderSubtle, scheme: colorScheme)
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
        case .demo: return SRTokens.color(.statusInfo, scheme: colorScheme)
        case .pro: return SRTokens.color(.routeVisited, scheme: colorScheme)
        case .privacy: return SRTokens.color(.routePrimary, scheme: colorScheme)
        case .offline: return SRTokens.color(.statusWarning, scheme: colorScheme)
        case .status: return SRTokens.color(.textSecondary, scheme: colorScheme)
        case .reveal: return SRTokens.color(.statusReveal, scheme: colorScheme)
        case .locked: return SRTokens.color(.statusLocked, scheme: colorScheme)
        }
    }
}

public struct SRChip: View {
    private let role: SRChipRole
    private let title: String
    private let icon: SRIconName?
    private let isSelected: Bool
    private let isDisabled: Bool
    private let accessibilityHintText: String
    private let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    public init(role: SRChipRole, title: String, icon: SRIconName? = nil, isSelected: Bool, isDisabled: Bool, accessibilityHint: String, action: @escaping () -> Void) {
        self.role = role
        self.title = title
        self.icon = icon
        self.isSelected = isSelected
        self.isDisabled = isDisabled
        self.accessibilityHintText = accessibilityHint
        self.action = action
    }

    @available(*, deprecated, message: "Use icon: SRIconName?.")
    public init(role: SRChipRole, title: String, `systemImage`: String?, isSelected: Bool, isDisabled: Bool, accessibilityHint: String, action: @escaping () -> Void) {
        self.init(role: role, title: title, icon: systemImage.flatMap(SRIconName.legacy), isSelected: isSelected, isDisabled: isDisabled, accessibilityHint: accessibilityHint, action: action)
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: SRTokens.spacing(.one)) {
                if let icon { SRIcon(icon, size: .iconSmall, accessibility: .decorative) }
                Text(title)
            }
            .font(SRTokens.font(.callout))
            .padding(.horizontal, SRTokens.spacing(.three))
            .frame(minHeight: SRTokens.size(.hitMinimum))
        }
        .buttonStyle(.plain)
        .foregroundStyle(SRTokens.color(.textPrimary, scheme: colorScheme))
        .background(fill, in: Capsule())
        .overlay { Capsule().stroke(border, lineWidth: isSelected ? 3 : 1) }
        .opacity(isDisabled ? 0.55 : 1)
        .disabled(isDisabled)
        .accessibilityLabel(title)
        .accessibilityHint(accessibilityHintText)
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
        .accessibilityAddTraits(role == .selectable && isSelected ? .isSelected : [])
    }

    private var fill: Color { isSelected ? SRTokens.color(.surfacePrivacy, scheme: colorScheme) : SRTokens.color(.surfaceRaised, scheme: colorScheme) }
    private var border: Color { isSelected ? SRTokens.color(.borderFocus, scheme: colorScheme) : SRTokens.color(.borderSubtle, scheme: colorScheme) }
}

public struct SRQuotaMeter: View {
    private let model: SRQuotaMeterModel
    private let state: SRPresentationState
    private let accessibilityLabelText: String
    private let accessibilityHintText: String
    @Environment(\.colorScheme) private var colorScheme

    public init(model: SRQuotaMeterModel, state: SRPresentationState, accessibilityLabel: String, accessibilityHint: String) {
        self.model = model
        self.state = state
        self.accessibilityLabelText = accessibilityLabel
        self.accessibilityHintText = accessibilityHint
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) { valueText; Spacer(minLength: SRTokens.spacing(.two)); statusText }
                VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) { valueText; statusText }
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

    private var valueText: some View { Text(model.valueText).font(SRTokens.font(.bodyEmphasis)) }
    private var statusText: some View { Text(statusTitle).font(SRTokens.font(.caption)).foregroundStyle(statusColor) }
    private var statusTitle: String {
        switch state {
        case .restricted, .offline: return "Unavailable"
        case .error: return "Error"
        default: return model.remaining == 0 ? "Exhausted" : "Remaining"
        }
    }
    private var statusColor: Color {
        switch state {
        case .error: return SRTokens.color(.statusCritical, scheme: colorScheme)
        case .restricted, .offline: return SRTokens.color(.statusWarning, scheme: colorScheme)
        default: return model.remaining == 0 ? SRTokens.color(.statusQuota, scheme: colorScheme) : SRTokens.color(.textSecondary, scheme: colorScheme)
        }
    }
    private var progressColor: Color { model.remaining == 0 || state == .restricted || state == .offline ? SRTokens.color(.statusQuota, scheme: colorScheme) : SRTokens.color(.routePrimary, scheme: colorScheme) }
}

public struct SRRoutePreview: View {
    private let model: SRRoutePreviewModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    public init(model: SRRoutePreviewModel) { self.model = model }

    public var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .bottomLeading) {
                RoundedRectangle(cornerRadius: SRTokens.radius(.card), style: .continuous).fill(SRTokens.color(.surfaceRaised, scheme: colorScheme))
                if model.state == .content {
                    SRRouteCanvas(points: model.points, style: model.style, increasedContrast: colorSchemeContrast == .increased, colorScheme: colorScheme, size: geometry.size)
                        .padding(SRTokens.spacing(.four))
                        .transition(.opacity)
                    SRRouteStyleLabel(style: model.style).padding(SRTokens.spacing(.two))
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

    private var routeStyleTitle: String { model.style.rawValue }
    private var stateTitle: String { model.state.rawValue }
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
                points.dropFirst().forEach { path.addLine(to: point($0)) }
            }
            .stroke(routeColor, style: StrokeStyle(lineWidth: SRTokens.routeWidth(style, increasedContrast: increasedContrast), lineCap: .round, lineJoin: .round, dash: SRTokens.routeDash(style)))
            if let first = points.first {
                Circle().fill(SRTokens.color(.surfaceBase, scheme: colorScheme)).overlay(Circle().stroke(routeColor, lineWidth: 2)).frame(width: 12, height: 12).position(point(first))
            }
            if let last = points.last {
                endpointMarker.position(point(last))
            }
        }
    }

    @ViewBuilder private var endpointMarker: some View {
        switch style {
        case .candidate: Diamond().fill(routeColor).frame(width: 18, height: 18)
        case .offRoute: Triangle().fill(routeColor).frame(width: 20, height: 18)
        case .normalized, .planned, .visited: Circle().fill(routeColor).frame(width: 18, height: 18)
        }
    }
    private func point(_ previewPoint: SRNormalizedPreviewPoint) -> CGPoint { CGPoint(x: previewPoint.x * size.width, y: previewPoint.y * size.height) }
    private var routeColor: Color {
        switch style {
        case .visited: return SRTokens.color(.routeVisited, scheme: colorScheme)
        case .candidate: return SRTokens.color(.routeAlternative, scheme: colorScheme)
        case .offRoute: return SRTokens.color(.routeOffRoute, scheme: colorScheme)
        case .normalized, .planned: return SRTokens.color(.routePrimary, scheme: colorScheme)
        }
    }
}

private struct Diamond: Shape { func path(in rect: CGRect) -> Path { Path { $0.move(to: CGPoint(x: rect.midX, y: rect.minY)); $0.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)); $0.addLine(to: CGPoint(x: rect.midX, y: rect.maxY)); $0.addLine(to: CGPoint(x: rect.minX, y: rect.midY)); $0.closeSubpath() } } }
private struct Triangle: Shape { func path(in rect: CGRect) -> Path { Path { $0.move(to: CGPoint(x: rect.midX, y: rect.minY)); $0.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY)); $0.addLine(to: CGPoint(x: rect.minX, y: rect.maxY)); $0.closeSubpath() } } }

private struct SRRouteStyleLabel: View {
    let style: SRRouteStyle
    var body: some View {
        SRSurfaceChrome(cornerRadius: .pill) { Text(style.rawValue).font(SRTokens.font(.caption)).padding(.horizontal, SRTokens.spacing(.two)).padding(.vertical, SRTokens.spacing(.one)) }
            .accessibilityHidden(true)
    }
}

private struct SRRouteStatus: View {
    let state: SRPresentationState
    var body: some View {
        VStack(spacing: SRTokens.spacing(.two)) {
            SRIcon(icon, size: .iconLarge, accessibility: .decorative)
            Text(title).font(SRTokens.font(.callout))
        }
    }
    private var title: String {
        switch state {
        case .loading: return "Loading route"
        case .error: return "Route unavailable"
        case .empty: return "No route"
        case .offline: return "Route unavailable offline"
        case .restricted: return "Route preview restricted"
        default: return "Route preview"
        }
    }
    private var icon: SRIconName {
        switch state {
        case .error: return .warning
        case .offline: return .offline
        case .restricted: return .privacyLocal
        case .success: return .success
        default: return .routeMap
        }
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
            Circle().fill(SRTokens.color(.surfaceRaised, scheme: colorScheme))
            avatarContent
        }
        .frame(width: SRTokens.size(size), height: SRTokens.size(size))
        .clipShape(Circle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabelText)
    }

    @ViewBuilder private var avatarContent: some View {
        switch kind {
        case .localImage:
            if let localImage { localImage.resizable().scaledToFill() } else { placeholder }
        case .initials:
            Text(initials).font(SRTokens.font(.caption)).foregroundStyle(SRTokens.color(.textPrimary, scheme: colorScheme))
        case .placeholder: placeholder
        case .blocked: SRIcon(.privacyMasked, size: .iconRegular, accessibility: .decorative)
        }
    }
    private var placeholder: some View { SRIcon(.shapeInitials, size: .iconRegular, accessibility: .decorative) }
}

public struct SRChallengeCard: View {
    private let model: SRChallengeCardModel
    private let accessibilityLabelText: String
    private let action: () -> Void
    public init(model: SRChallengeCardModel, accessibilityLabel: String, action: @escaping () -> Void) { self.model = model; self.accessibilityLabelText = accessibilityLabel; self.action = action }
    public var body: some View {
        SRCard(variant: .room, isTappable: false, accessibilityLabel: accessibilityLabelText) {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
                Text(model.title).font(SRTokens.font(.title3))
                Text(model.shapeSummary).font(SRTokens.font(.body))
                Text(model.timeWindow).font(SRTokens.font(.caption))
                SRBadge(kind: .status, title: model.stateLabel, accessibilityLabel: model.stateLabel)
                SRButton(title: model.primaryActionLabel, icon: .challenge, style: .secondary, accessibilityHint: model.primaryActionLabel, action: action)
            }
        }
    }
}

public struct SRStateView: View {
    private let model: SRStateViewModel
    private let retryTitle: String?
    private let retryAction: (() -> Void)?
    @AccessibilityFocusState private var outcomeFocused: Bool
    @Environment(\.colorScheme) private var colorScheme

    public init(model: SRStateViewModel, retryTitle: String?, retryAction: (() -> Void)?) { self.model = model; self.retryTitle = retryTitle; self.retryAction = retryAction }

    public var body: some View {
        VStack(spacing: SRTokens.spacing(.three)) {
            SRStateMessage(model: model, icon: icon, iconColor: iconColor)
                .accessibilityFocused($outcomeFocused)
            if let retryTitle, let retryAction {
                SRButton(title: retryTitle, icon: .retry, style: .secondary, accessibilityHint: retryTitle, action: retryAction)
            }
        }
        .frame(maxWidth: SRTokens.size(.contentMax))
        .onAppear { requestOutcomeFocus(for: model.state) }
        .onChange(of: model.state) { _, newState in requestOutcomeFocus(for: newState) }
    }

    private func requestOutcomeFocus(for state: SRPresentationState) { outcomeFocused = state == .error || state == .success }
    private var icon: SRIconName {
        switch model.state {
        case .loading: return .routeCreate
        case .empty: return .result
        case .offline: return .offline
        case .restricted: return .privacyLocal
        case .error: return .warning
        case .success: return .success
        case .content, .idle: return .result
        }
    }
    private var iconColor: Color {
        switch model.state {
        case .error: return SRTokens.color(.statusCritical, scheme: colorScheme)
        case .offline, .restricted: return SRTokens.color(.statusWarning, scheme: colorScheme)
        case .success: return SRTokens.color(.statusSuccess, scheme: colorScheme)
        default: return SRTokens.color(.statusInfo, scheme: colorScheme)
        }
    }
}

private struct SRStateMessage: View {
    let model: SRStateViewModel
    let icon: SRIconName
    let iconColor: Color
    @Environment(\.colorScheme) private var colorScheme
    var body: some View {
        VStack(spacing: SRTokens.spacing(.three)) {
            SRIcon(icon, size: .iconLarge, accessibility: .decorative).foregroundStyle(iconColor)
            Text(model.title).font(SRTokens.font(.title3)).multilineTextAlignment(.center)
            Text(model.message).font(SRTokens.font(.body)).foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme)).multilineTextAlignment(.center)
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

    public init(kind: SRPrivacyKind, title: String, message: String, accessibilityHint: String) { self.kind = kind; self.title = title; self.message = message; self.accessibilityHintText = accessibilityHint }
    public var body: some View {
        HStack(alignment: .top, spacing: SRTokens.spacing(.two)) {
            SRIcon(icon, size: .iconRegular, accessibility: .decorative)
            VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) { Text(title).font(SRTokens.font(.bodyEmphasis)); Text(message).font(SRTokens.font(.caption)) }
        }
        .padding(SRTokens.spacing(.three))
        .foregroundStyle(SRTokens.color(.textPrimary, scheme: colorScheme))
        .background(SRTokens.color(.surfacePrivacy, scheme: colorScheme), in: RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
        .accessibilityValue(message)
        .accessibilityHint(accessibilityHintText)
    }
    private var icon: SRIconName { kind == .normalizedShare ? .privacyMasked : .privacyLocal }
}

public struct SRScoreView: View {
    private let model: SRScoreModel
    private let accessibilityLabelText: String
    private let accessibilityHintText: String
    @Environment(\.colorScheme) private var colorScheme
    public init(model: SRScoreModel, accessibilityLabel: String, accessibilityHint: String) { self.model = model; self.accessibilityLabelText = accessibilityLabel; self.accessibilityHintText = accessibilityHint }
    public var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) {
            Text(model.label).font(SRTokens.font(.caption))
            Text(model.value, format: .number.precision(.fractionLength(0))).font(SRTokens.font(.metricSecondary))
            ProgressView(value: model.value, total: 100).tint(SRTokens.color(.routePrimary, scheme: colorScheme)).accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabelText)
        .accessibilityValue("\(model.value.formatted(.number.precision(.fractionLength(0)))) out of 100")
        .accessibilityHint(accessibilityHintText)
    }
}

public enum SRResultCardKind: String, CaseIterable, Sendable { case local, shared, manual, demo, reveal }

public struct SRResultCard: View {
    private let kind: SRResultCardKind
    private let title: String
    private let detail: String
    private let disclosure: String
    public init(kind: SRResultCardKind, title: String, detail: String, disclosure: String) { self.kind = kind; self.title = title; self.detail = detail; self.disclosure = disclosure }
    public var body: some View {
        SRCard(variant: .result, isTappable: false, accessibilityLabel: title) {
            HStack(alignment: .top, spacing: SRTokens.spacing(.three)) {
                SRIcon(icon, size: .iconLarge, accessibility: .decorative)
                VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) {
                    Text(title).font(SRTokens.font(.title3))
                    Text(detail).font(SRTokens.font(.body))
                    Text(disclosure).font(SRTokens.font(.caption))
                }
            }
        }
    }
    private var icon: SRIconName { kind == .reveal ? .reveal : kind == .shared ? .share : .result }
}
