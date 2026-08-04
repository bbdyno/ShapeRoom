import SwiftUI

public struct SRTabDockItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let systemImage: String

    public init(id: String, title: String, systemImage: String) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
    }
}

public struct SRTabDock: View {
    private let items: [SRTabDockItem]
    private let selectedID: String
    private let onSelect: (String) -> Void
    @Environment(\.colorScheme) private var colorScheme

    public init(items: [SRTabDockItem], selectedID: String, onSelect: @escaping (String) -> Void) {
        self.items = items
        self.selectedID = selectedID
        self.onSelect = onSelect
    }

    public var body: some View {
        HStack(spacing: SRTokens.spacing(.one)) {
            ForEach(items) { item in
                SRTabDockButton(item: item, isSelected: item.id == selectedID) {
                    onSelect(item.id)
                }
            }
        }
        .padding(SRTokens.spacing(.two))
        .background(SRTokens.color(.surfaceElevated, scheme: colorScheme), in: dockShape)
        .overlay { dockShape.stroke(SRTokens.color(.borderSubtle, scheme: colorScheme), lineWidth: 1) }
        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.30 : 0.13), radius: 22, y: 10)
        .padding(.horizontal, SRTokens.spacing(.four))
    }

    private var dockShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: SRTokens.radius(.sheetSection), style: .continuous)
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
                Image(systemName: item.systemImage)
                    .font(.title3.weight(.semibold))
                    .symbolVariant(isSelected ? .fill : .none)
                Text(item.title)
                    .font(SRTokens.font(.badge))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? SRTokens.color(.textInverse, scheme: colorScheme) : SRTokens.color(.textSecondary, scheme: colorScheme))
            .frame(maxWidth: .infinity)
            .frame(minHeight: 58)
            .background(isSelected ? SRTokens.color(.inkRoute, scheme: colorScheme) : .clear, in: RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(SRPressScaleButtonStyle())
        .accessibilityLabel(item.title)
        .accessibilityIdentifier("tab.dock.\(item.id)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

public struct SRFloatingActionBar<Content: View>: View {
    private let content: Content
    @Environment(\.colorScheme) private var colorScheme

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        content
            .padding(SRTokens.spacing(.three))
            .background(SRTokens.color(.surfaceElevated, scheme: colorScheme), in: RoundedRectangle(cornerRadius: SRTokens.radius(.sheetSection), style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: SRTokens.radius(.sheetSection), style: .continuous)
                    .stroke(SRTokens.color(.borderSubtle, scheme: colorScheme), lineWidth: 1)
            }
            .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.24 : 0.10), radius: 18, y: 8)
    }
}

public struct SRTextInput: View {
    private let title: String
    private let placeholder: String
    private let systemImage: String
    @Binding private var text: String
    @Environment(\.colorScheme) private var colorScheme

    public init(title: String, placeholder: String, systemImage: String, text: Binding<String>) {
        self.title = title
        self.placeholder = placeholder
        self.systemImage = systemImage
        _text = text
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
            Text(title)
                .font(SRTokens.font(.caption))
                .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
            HStack(spacing: SRTokens.spacing(.three)) {
                Image(systemName: systemImage)
                    .foregroundStyle(SRTokens.color(.inkRoute, scheme: colorScheme))
                    .accessibilityHidden(true)
                TextField(placeholder, text: $text)
                    .textFieldStyle(.plain)
                    .font(SRTokens.font(.body))
            }
            .padding(.horizontal, SRTokens.spacing(.four))
            .frame(minHeight: SRTokens.size(.buttonRegular))
            .background(SRTokens.color(.surfaceSecondary, scheme: colorScheme), in: RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous))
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
