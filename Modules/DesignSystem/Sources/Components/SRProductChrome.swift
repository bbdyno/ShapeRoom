import SwiftUI

public struct SRTabDockItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let icon: SRIconName?
    public let destination: SRRootDestination?

    public init(destination: SRRootDestination, title: String? = nil) {
        self.id = destination.rawValue
        self.title = title ?? destination.defaultLabel
        self.icon = destination.icon
        self.destination = destination
    }

    /// Compatibility-only initializer for the historical app shell. Unknown aliases omit decoration.
    @available(*, deprecated, message: "Use init(destination:title:) with SRRootDestination.")
    public init(id: String, title: String, `systemImage`: String) {
        self.id = id
        self.title = title
        self.icon = SRIconName.legacy(systemImage)
        self.destination = SRRootDestination(rawValue: id)
    }
}

public struct SRTabDockConfiguration: Equatable, Sendable {
    public let items: [SRRootDestination]

    public init(items: [SRRootDestination]) throws {
        guard items == SRRootDestination.allCases else {
            throw SRDesignSystemError.invalidDockItems
        }
        self.items = items
    }

    public static let required = try! SRTabDockConfiguration(items: SRRootDestination.allCases)
}

/// The accessibility-preserving four-destination product dock.
public struct SRTabDock: View {
    private let items: [SRTabDockItem]
    private let selectedID: String
    private let onSelect: (String) -> Void
    private let conditions: SRSurfaceConditions?

    /// Primary API. The configuration enforces the frozen destination order.
    public init(
        configuration: SRTabDockConfiguration = .required,
        selected: SRRootDestination,
        surfaceConditions: SRSurfaceConditions? = nil,
        onSelect: @escaping (SRRootDestination) -> Void
    ) {
        self.items = configuration.items.map { SRTabDockItem(destination: $0) }
        self.selectedID = selected.rawValue
        self.conditions = surfaceConditions
        self.onSelect = { id in
            guard let destination = SRRootDestination(rawValue: id) else { return }
            onSelect(destination)
        }
    }

    /// Deprecated source-compatible bridge for unowned G0 callers. It does not render stock artwork.
    @available(*, deprecated, message: "Use the SRRootDestination initializer.")
    public init(items: [SRTabDockItem], selectedID: String, onSelect: @escaping (String) -> Void) {
        self.items = items
        self.selectedID = selectedID
        self.conditions = nil
        self.onSelect = onSelect
    }

    public var body: some View {
        SRSurfaceChrome(conditions: conditions, cornerRadius: .sheet) {
            HStack(spacing: SRTokens.spacing(.one)) {
                ForEach(items) { item in
                    SRTabDockButton(item: item, isSelected: item.id == selectedID) {
                        onSelect(item.id)
                    }
                }
            }
            .padding(SRTokens.spacing(.two))
        }
        .padding(.horizontal, SRTokens.spacing(.four))
    }
}

private struct SRTabDockButton: View {
    let item: SRTabDockItem
    let isSelected: Bool
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: action) {
            VStack(spacing: SRTokens.spacing(.one)) {
                if let icon = item.icon {
                    SRIcon(icon, size: .iconRegular, accessibility: .decorative)
                }
                Text(item.title)
                    .font(SRTokens.font(.badge))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.85)
            }
            .foregroundStyle(isSelected ? SRTokens.color(.textInverse, scheme: colorScheme) : SRTokens.color(.textSecondary, scheme: colorScheme))
            .frame(maxWidth: .infinity)
            .frame(minWidth: SRTokens.size(.hitMinimum), minHeight: 58)
            .padding(.vertical, SRTokens.spacing(.one))
            .background(selectionFill, in: RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous)
                    .stroke(isSelected ? SRTokens.color(.borderFocus, scheme: colorScheme) : .clear, lineWidth: isSelected ? 2 : 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(SRPressScaleButtonStyle())
        .accessibilityLabel(item.title)
        .accessibilityIdentifier(item.destination?.accessibilityIdentifier ?? "tab.\(item.id)")
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var selectionFill: Color {
        isSelected ? SRTokens.color(.routePrimary, scheme: colorScheme) : .clear
    }
}

/// The sole DesignSystem material/elevation adapter. Changing mode never changes content hierarchy.
public struct SRSurfaceChrome<Content: View>: View {
    private let content: Content
    private let injectedConditions: SRSurfaceConditions?
    private let cornerRadius: SRRadiusToken
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @Environment(\.colorScheme) private var colorScheme

    public init(
        conditions: SRSurfaceConditions? = nil,
        cornerRadius: SRRadiusToken = .card,
        @ViewBuilder content: () -> Content
    ) {
        self.injectedConditions = conditions
        self.cornerRadius = cornerRadius
        self.content = content()
    }

    public var body: some View {
        SRSurfaceChromeContent(content: content, mode: mode, cornerRadius: cornerRadius, colorScheme: colorScheme)
    }

    public var mode: SRSurfaceMode {
        SRSurfaceModeResolver.resolve(injectedConditions ?? automaticConditions)
    }

    private var automaticConditions: SRSurfaceConditions {
        let osMajorVersion: Int
        if #available(iOS 26.0, *) {
            osMajorVersion = 26
        } else {
            osMajorVersion = 25
        }
        return SRSurfaceConditions(
            osMajorVersion: osMajorVersion,
            reduceTransparency: reduceTransparency,
            increasedContrast: colorSchemeContrast == .increased,
            sampledContrastPasses: true
        )
    }
}

private struct SRSurfaceChromeContent<Content: View>: View {
    let content: Content
    let mode: SRSurfaceMode
    let cornerRadius: SRRadiusToken
    let colorScheme: ColorScheme

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: SRTokens.radius(cornerRadius), style: .continuous)
    }

    var body: some View {
        Group {
            if mode == .liquid {
                liquidContent
            } else {
                fallbackContent
            }
        }
    }

    @ViewBuilder
    private var liquidContent: some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            content
                .glassEffect(.regular, in: shape)
                .overlay { shape.stroke(SRTokens.color(.borderSubtle, scheme: colorScheme), lineWidth: 1) }
        } else {
            fallbackContent
        }
    }

    @ViewBuilder
    private var fallbackContent: some View {
        if mode == .tonalFallback {
            content
                .background {
                    shape
                        .fill(.thinMaterial)
                        .overlay {
                            shape.fill(
                                SRTokens.color(.surfaceRaised, scheme: colorScheme, surfaceMode: mode)
                                    .opacity(0.22)
                            )
                        }
                }
                .overlay { shape.stroke(border, lineWidth: 1) }
                .shadow(color: SRTokens.shadowColor(scheme: colorScheme), radius: 12, y: 4)
        } else {
            content
                .background(SRTokens.color(surfaceToken, scheme: colorScheme, surfaceMode: mode), in: shape)
                .overlay { shape.stroke(border, lineWidth: mode == .highContrast ? 2 : 1) }
                .shadow(color: mode == .highContrast ? .clear : SRTokens.shadowColor(scheme: colorScheme), radius: 12, y: 4)
        }
    }

    private var surfaceToken: SRColorToken {
        switch mode {
        case .tonalFallback: return .surfaceRaised
        case .opaqueFallback: return .surfaceOpaqueFallback
        case .highContrast: return .surfaceOpaqueFallback
        case .liquid: return .surfaceLiquid
        }
    }

    private var border: Color {
        SRTokens.color(mode == .highContrast ? .borderHighContrast : .borderSubtle, scheme: colorScheme, surfaceMode: mode)
    }
}

public struct SRNavigationChrome<Content: View>: View {
    private let title: String
    private let leadingIcon: SRIconName?
    private let leadingLabel: String
    private let leadingAction: (() -> Void)?
    private let contextIcon: SRIconName?
    private let contextLabel: String
    private let contextAction: (() -> Void)?
    private let content: Content

    public init(
        title: String,
        leadingIcon: SRIconName? = nil,
        leadingLabel: String = "",
        leadingAction: (() -> Void)? = nil,
        contextIcon: SRIconName? = nil,
        contextLabel: String = "",
        contextAction: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.leadingIcon = leadingIcon
        self.leadingLabel = leadingLabel
        self.leadingAction = leadingAction
        self.contextIcon = contextIcon
        self.contextLabel = contextLabel
        self.contextAction = contextAction
        self.content = content()
    }

    public var body: some View {
        VStack(spacing: SRTokens.spacing(.three)) {
            SRSurfaceChrome(cornerRadius: .control) {
                HStack(spacing: SRTokens.spacing(.two)) {
                    SRChromeIconButton(icon: leadingIcon, label: leadingLabel, action: leadingAction)
                    Text(title)
                        .font(SRTokens.font(.title3))
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityAddTraits(.isHeader)
                    SRChromeIconButton(icon: contextIcon, label: contextLabel, action: contextAction)
                }
                .padding(.horizontal, SRTokens.spacing(.three))
                .padding(.vertical, SRTokens.spacing(.two))
            }
            content
        }
    }
}

private struct SRChromeIconButton: View {
    let icon: SRIconName?
    let label: String
    let action: (() -> Void)?

    var body: some View {
        if let icon, let action {
            Button(action: action) {
                SRIcon(icon, size: .iconRegular, accessibility: .iconControl(label: label))
                    .frame(width: SRTokens.size(.hitMinimum), height: SRTokens.size(.hitMinimum))
            }
            .buttonStyle(SRPressScaleButtonStyle())
        } else {
            Color.clear.frame(width: SRTokens.size(.hitMinimum), height: SRTokens.size(.hitMinimum))
        }
    }
}

public struct SRMapOverlay<Content: View>: View {
    private let summary: String
    private let content: Content

    public init(summary: String, @ViewBuilder content: () -> Content) {
        self.summary = summary
        self.content = content()
    }

    public var body: some View {
        SRSurfaceChrome(cornerRadius: .control) {
            content.padding(SRTokens.spacing(.three))
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(summary)
    }
}

public struct SRBottomSheet<Content: View>: View {
    private let title: String
    private let content: Content

    public init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    public var body: some View {
        SRSurfaceChrome(cornerRadius: .sheet) {
            ScrollView {
                VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                    Text(title).font(SRTokens.font(.title2)).accessibilityAddTraits(.isHeader)
                    content
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(SRTokens.spacing(.five))
            }
        }
    }
}

public struct SRFloatingActionBar<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        SRSurfaceChrome(cornerRadius: .sheet) {
            content.padding(SRTokens.spacing(.three))
        }
    }
}

public struct SRTextInput: View {
    private let title: String
    private let placeholder: String
    private let icon: SRIconName?
    @Binding private var text: String
    @Environment(\.colorScheme) private var colorScheme

    @available(*, deprecated, message: "Use a caller-owned label and SRIconName with a dedicated input component.")
    public init(title: String, placeholder: String, `systemImage`: String, text: Binding<String>) {
        self.title = title
        self.placeholder = placeholder
        self.icon = SRIconName.legacy(systemImage)
        _text = text
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
            Text(title)
                .font(SRTokens.font(.caption))
                .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
            HStack(spacing: SRTokens.spacing(.three)) {
                if let icon {
                    SRIcon(icon, size: .iconRegular, accessibility: .decorative)
                }
                TextField(placeholder, text: $text)
                    .textFieldStyle(.plain)
                    .font(SRTokens.font(.body))
            }
            .padding(.horizontal, SRTokens.spacing(.four))
            .frame(minHeight: SRTokens.size(.buttonRegular))
            .background(SRTokens.color(.surfaceRaised, scheme: colorScheme), in: RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous)
                    .stroke(SRTokens.color(.borderSubtle, scheme: colorScheme), lineWidth: 1)
            }
        }
    }
}

public struct SRPressScaleButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.82 : 1)
            .animation(SRTokens.animation(.quick, reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}
