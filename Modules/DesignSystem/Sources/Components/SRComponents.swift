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
    @Environment(\.colorScheme) private var colorScheme

    public init(title: String, systemImage: String?, style: SRButtonStyle, size: SRControlSize, isLoading: Bool, isDisabled: Bool, accessibilityHint: String, action: @escaping () -> Void) {
        self.title = title; self.systemImage = systemImage; self.style = style; self.size = size
        self.isLoading = isLoading; self.isDisabled = isDisabled; self.accessibilityHintText = accessibilityHint; self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: SRTokens.spacing(.two)) {
                if isLoading { ProgressView().tint(foregroundColor) }
                else if let systemImage { Image(systemName: systemImage) }
                Text(title)
            }
            .font(SRTokens.font(.button))
            .frame(maxWidth: .infinity)
            .frame(minHeight: size == .large ? SRTokens.size(.buttonLarge) : SRTokens.size(.buttonRegular))
        }
        .buttonStyle(.plain)
        .foregroundStyle(foregroundColor)
        .background(backgroundColor, in: RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous).stroke(borderColor, lineWidth: 1) }
        .opacity(isDisabled ? 0.55 : 1)
        .disabled(isDisabled || isLoading)
        .accessibilityLabel(title)
        .accessibilityHint(accessibilityHintText)
        .accessibilityValue(isLoading ? "Loading" : (isDisabled ? "Unavailable" : "Ready"))
    }

    private var foregroundColor: Color {
        switch style { case .primary: SRTokens.color(.textInverse, scheme: colorScheme); case .destructive: SRTokens.color(.textInverse, scheme: colorScheme); default: SRTokens.color(.textPrimary, scheme: colorScheme) }
    }
    private var backgroundColor: Color {
        switch style { case .primary: SRTokens.color(.inkRoute, scheme: colorScheme); case .secondary: SRTokens.color(.surfaceSecondary, scheme: colorScheme); case .tertiary: .clear; case .destructive: SRTokens.color(.semanticCritical, scheme: colorScheme) }
    }
    private var borderColor: Color { style == .tertiary ? SRTokens.color(.borderStrong, scheme: colorScheme) : .clear }
}

public struct SRCard<Content: View>: View {
    private let variant: SRCardVariant
    private let isTappable: Bool
    private let accessibilityLabelText: String
    private let content: Content
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    public init(variant: SRCardVariant, isTappable: Bool, accessibilityLabel: String, @ViewBuilder content: () -> Content) {
        self.variant = variant; self.isTappable = isTappable; self.accessibilityLabelText = accessibilityLabel; self.content = content()
    }

    public var body: some View {
        content
            .padding(SRTokens.spacing(.five))
            .frame(maxWidth: SRTokens.size(.contentMax), alignment: .leading)
            .background(fill, in: RoundedRectangle(cornerRadius: SRTokens.radius(.card), style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: SRTokens.radius(.card), style: .continuous).stroke(border, lineWidth: variant == .selected ? 3 : 1) }
            .shadow(color: colorScheme == .dark ? .clear : Color.black.opacity(0.08), radius: 8, y: 2)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(accessibilityLabelText)
            .accessibilityAddTraits(isTappable ? .isButton : [])
            .dynamicTypeSize(...DynamicTypeSize.accessibility5)
    }

    private var fill: Color { variant == .privacy ? SRTokens.color(.surfacePrivacy, scheme: colorScheme) : SRTokens.color(.surfacePrimary, scheme: colorScheme) }
    private var border: Color { switch variant { case .selected: SRTokens.color(.focus, scheme: colorScheme); case .warning: SRTokens.color(.semanticWarning, scheme: colorScheme); default: SRTokens.color(.borderSubtle, scheme: colorScheme) } }
}

public struct SRBadge: View {
    private let kind: SRBadgeKind; private let title: String; private let accessibilityLabelText: String
    @Environment(\.colorScheme) private var colorScheme
    public init(kind: SRBadgeKind, title: String, accessibilityLabel: String) { self.kind = kind; self.title = title; self.accessibilityLabelText = accessibilityLabel }
    public var body: some View {
        Text(title).font(SRTokens.font(.badge)).padding(.horizontal, SRTokens.spacing(.two)).padding(.vertical, SRTokens.spacing(.one))
            .foregroundStyle(color).background(color.opacity(0.14), in: Capsule()).accessibilityLabel(accessibilityLabelText)
    }
    private var color: Color { switch kind { case .demo: SRTokens.color(.semanticInfo, scheme: colorScheme); case .pro: SRTokens.color(.inkRouteVisited, scheme: colorScheme); case .privacy: SRTokens.color(.inkRoute, scheme: colorScheme); case .offline: SRTokens.color(.semanticWarning, scheme: colorScheme); case .status: SRTokens.color(.textSecondary, scheme: colorScheme) } }
}

public struct SRChip: View {
    private let role: SRChipRole; private let title: String; private let systemImage: String?; private let isSelected: Bool; private let isDisabled: Bool; private let accessibilityHintText: String; private let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    public init(role: SRChipRole, title: String, systemImage: String?, isSelected: Bool, isDisabled: Bool, accessibilityHint: String, action: @escaping () -> Void) { self.role = role; self.title = title; self.systemImage = systemImage; self.isSelected = isSelected; self.isDisabled = isDisabled; self.accessibilityHintText = accessibilityHint; self.action = action }
    public var body: some View {
        Button(action: action) { Label(title, systemImage: systemImage ?? "circle").font(SRTokens.font(.callout)).padding(.horizontal, SRTokens.spacing(.three)).frame(minHeight: SRTokens.size(.hitMinimum)) }
            .buttonStyle(.plain).foregroundStyle(SRTokens.color(.textPrimary, scheme: colorScheme))
            .background(isSelected ? SRTokens.color(.surfacePrivacy, scheme: colorScheme) : SRTokens.color(.surfaceSecondary, scheme: colorScheme), in: Capsule())
            .overlay { Capsule().stroke(isSelected ? SRTokens.color(.focus, scheme: colorScheme) : SRTokens.color(.borderSubtle, scheme: colorScheme), lineWidth: isSelected ? 3 : 1) }
            .disabled(isDisabled).opacity(isDisabled ? 0.55 : 1).accessibilityLabel(title).accessibilityHint(accessibilityHintText).accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

public struct SRQuotaMeter: View {
    private let model: SRQuotaMeterModel; private let state: SRPresentationState; private let accessibilityLabelText: String; private let accessibilityHintText: String
    @Environment(\.colorScheme) private var colorScheme
    public init(model: SRQuotaMeterModel, state: SRPresentationState, accessibilityLabel: String, accessibilityHint: String) { self.model = model; self.state = state; self.accessibilityLabelText = accessibilityLabel; self.accessibilityHintText = accessibilityHint }
    public var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
            HStack { Text(model.valueText).font(SRTokens.font(.bodyEmphasis)); Spacer(); Text(statusText).font(SRTokens.font(.caption)) }
            if let limit { ProgressView(value: Double(model.remaining), total: Double(max(limit, 1))).tint(SRTokens.color(.inkRoute, scheme: colorScheme)) }
        }.accessibilityElement(children: .combine).accessibilityLabel(accessibilityLabelText).accessibilityValue(model.valueText).accessibilityHint(accessibilityHintText)
    }
    private var limit: Int? { model.limit }
    private var statusText: String { switch state { case .restricted: "Unavailable"; case .error: "Error"; default: model.remaining == 0 ? "Exhausted" : "Remaining" } }
}

public struct SRRoutePreview: View {
    private let model: SRRoutePreviewModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    public init(model: SRRoutePreviewModel) { self.model = model }
    public var body: some View {
        GeometryReader { geometry in
            ZStack {
                RoundedRectangle(cornerRadius: SRTokens.radius(.card), style: .continuous).fill(SRTokens.color(.surfaceSecondary, scheme: colorScheme))
                if model.state == .content {
                    Path { path in
                        guard let first = model.points.first else { return }
                        path.move(to: CGPoint(x: first.x * geometry.size.width, y: first.y * geometry.size.height))
                        for point in model.points.dropFirst() { path.addLine(to: CGPoint(x: point.x * geometry.size.width, y: point.y * geometry.size.height)) }
                    }.stroke(routeColor, style: StrokeStyle(lineWidth: SRTokens.routeWidth(model.style), lineCap: .round, lineJoin: .round, dash: SRTokens.routeDash(model.style)))
                } else { Label(stateTitle, systemImage: stateSymbol).font(SRTokens.font(.callout)).foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme)) }
            }
        }.frame(minHeight: 160).accessibilityElement(children: .ignore).accessibilityLabel(model.accessibilitySummary).accessibilityValue("\(model.style.rawValue), \(model.state.rawValue)").accessibilityHint("Route preview")
            .animation(SRTokens.animation(.routeReveal, reduceMotion: reduceMotion), value: model.points)
    }
    private var routeColor: Color { switch model.style { case .visited: SRTokens.color(.inkRouteVisited, scheme: colorScheme); case .candidate: SRTokens.color(.inkRouteSecondary, scheme: colorScheme); case .offRoute: SRTokens.color(.semanticWarning, scheme: colorScheme); default: SRTokens.color(.inkRoute, scheme: colorScheme) } }
    private var stateTitle: String { switch model.state { case .loading: "Loading route"; case .error: "Route unavailable"; case .empty: "No route"; default: "Route preview" } }
    private var stateSymbol: String { model.state == .error ? "exclamationmark.triangle" : "point.3.connected.trianglepath.dotted" }
}

public struct SRRoomAvatar: View {
    private let kind: SRAvatarKind; private let initials: String; private let localImage: Image?; private let size: SRSizeToken; private let accessibilityLabelText: String
    @Environment(\.colorScheme) private var colorScheme
    public init(kind: SRAvatarKind, initials: String, localImage: Image?, size: SRSizeToken, accessibilityLabel: String) { self.kind = kind; self.initials = initials; self.localImage = localImage; self.size = size; self.accessibilityLabelText = accessibilityLabel }
    public var body: some View {
        Group { if kind == .localImage, let localImage { localImage.resizable().scaledToFill() } else { Image(systemName: kind == .blocked ? "hand.raised.fill" : kind == .placeholder ? "person.fill.questionmark" : "person.crop.circle.fill") } }
            .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme)).frame(width: SRTokens.size(size), height: SRTokens.size(size)).background(SRTokens.color(.surfaceSecondary, scheme: colorScheme), in: Circle()).clipShape(Circle()).overlay { if kind == .initials { Text(initials).font(SRTokens.font(.caption)) } }.accessibilityLabel(accessibilityLabelText)
    }
}

public struct SRChallengeCard: View {
    private let model: SRChallengeCardModel; private let accessibilityLabelText: String; private let action: () -> Void
    public init(model: SRChallengeCardModel, accessibilityLabel: String, action: @escaping () -> Void) { self.model = model; self.accessibilityLabelText = accessibilityLabel; self.action = action }
    public var body: some View {
        SRCard(variant: .standard, isTappable: true, accessibilityLabel: accessibilityLabelText) {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) { Text(model.title).font(SRTokens.font(.title3)); Text(model.shapeSummary).font(SRTokens.font(.body)); Text(model.timeWindow).font(SRTokens.font(.caption)); SRBadge(kind: .status, title: model.stateLabel, accessibilityLabel: model.stateLabel); SRButton(title: model.primaryActionLabel, systemImage: nil, style: .secondary, size: .regular, isLoading: false, isDisabled: false, accessibilityHint: model.primaryActionLabel, action: action) }
        }
    }
}

public struct SRStateView: View {
    private let model: SRStateViewModel; private let retryTitle: String?; private let retryAction: (() -> Void)?
    @Environment(\.colorScheme) private var colorScheme
    public init(model: SRStateViewModel, retryTitle: String?, retryAction: (() -> Void)?) { self.model = model; self.retryTitle = retryTitle; self.retryAction = retryAction }
    public var body: some View {
        VStack(spacing: SRTokens.spacing(.three)) { Image(systemName: symbol).font(.system(size: SRTokens.size(.iconLarge))).foregroundStyle(color); Text(model.title).font(SRTokens.font(.title3)); Text(model.message).font(SRTokens.font(.body)).multilineTextAlignment(.center); if let retryTitle, let retryAction { SRButton(title: retryTitle, systemImage: "arrow.clockwise", style: .secondary, size: .regular, isLoading: false, isDisabled: false, accessibilityHint: retryTitle, action: retryAction) } }
            .frame(maxWidth: SRTokens.size(.contentMax)).accessibilityElement(children: .combine).accessibilityLabel(model.title).accessibilityValue(model.message)
    }
    private var symbol: String { switch model.state { case .loading: "hourglass"; case .empty: "tray"; case .offline: "wifi.slash"; case .restricted: "lock"; case .error: "exclamationmark.triangle"; case .success: "checkmark.circle"; case .content, .idle: "info.circle" } }
    private var color: Color { model.state == .error ? SRTokens.color(.semanticCritical, scheme: colorScheme) : SRTokens.color(.semanticInfo, scheme: colorScheme) }
}

public struct SRPrivacyLabel: View {
    private let kind: SRPrivacyKind; private let title: String; private let message: String; private let accessibilityHintText: String
    @Environment(\.colorScheme) private var colorScheme
    public init(kind: SRPrivacyKind, title: String, message: String, accessibilityHint: String) { self.kind = kind; self.title = title; self.message = message; self.accessibilityHintText = accessibilityHint }
    public var body: some View { Label { VStack(alignment: .leading) { Text(title).font(SRTokens.font(.bodyEmphasis)); Text(message).font(SRTokens.font(.caption)) } } icon: { Image(systemName: kind == .permissionPrimer ? "location.shield" : "lock.shield") }.padding(SRTokens.spacing(.three)).background(SRTokens.color(.surfacePrivacy, scheme: colorScheme), in: RoundedRectangle(cornerRadius: SRTokens.radius(.control))).accessibilityElement(children: .combine).accessibilityLabel(title).accessibilityValue(message).accessibilityHint(accessibilityHintText) }
}

public struct SRScoreView: View {
    private let model: SRScoreModel; private let accessibilityLabelText: String; private let accessibilityHintText: String
    @Environment(\.colorScheme) private var colorScheme
    public init(model: SRScoreModel, accessibilityLabel: String, accessibilityHint: String) { self.model = model; self.accessibilityLabelText = accessibilityLabel; self.accessibilityHintText = accessibilityHint }
    public var body: some View { VStack(alignment: .leading) { Text(model.label).font(SRTokens.font(.caption)); Text(model.value, format: .number.precision(.fractionLength(0))).font(SRTokens.font(.metricSecondary)); ProgressView(value: model.value, total: 100).tint(SRTokens.color(.inkRoute, scheme: colorScheme)) }.accessibilityElement(children: .combine).accessibilityLabel(accessibilityLabelText).accessibilityValue("\(Int(model.value)) out of 100").accessibilityHint(accessibilityHintText) }
}
