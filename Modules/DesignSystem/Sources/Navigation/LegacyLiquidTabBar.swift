import SwiftUI

public struct LegacyLiquidTabItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let assetName: String
    public let accessibilityHint: String
    public let badgeCount: Int

    public init(
        id: String,
        title: String,
        assetName: String,
        accessibilityHint: String,
        badgeCount: Int = 0
    ) {
        self.id = id
        self.title = title
        self.assetName = assetName
        self.accessibilityHint = accessibilityHint
        self.badgeCount = max(0, badgeCount)
    }
}

public struct LegacyLiquidTabBar: View {
    private let items: [LegacyLiquidTabItem]
    private let selectedID: String
    private let onSelect: (String) -> Void
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    public init(
        items: [LegacyLiquidTabItem],
        selectedID: String,
        onSelect: @escaping (String) -> Void
    ) {
        self.items = items
        self.selectedID = selectedID
        self.onSelect = onSelect
    }

    public var body: some View {
        HStack(spacing: SRTokens.spacing(.one)) {
            ForEach(items) { item in
                LegacyLiquidTabButton(
                    item: item,
                    isSelected: item.id == selectedID,
                    compactHeight: verticalSizeClass == .compact,
                    action: { onSelect(item.id) }
                )
            }
        }
        .padding(.horizontal, SRTokens.spacing(.two))
        .padding(.vertical, verticalSizeClass == .compact ? 0 : SRTokens.spacing(.one))
        .frame(minHeight: verticalSizeClass == .compact ? 52 : 60)
        .background {
            LegacyLiquidTabSurface(
                reduceTransparency: reduceTransparency,
                increasedContrast: colorSchemeContrast == .increased,
                colorScheme: colorScheme
            )
        }
        .padding(.horizontal, SRTokens.spacing(.four))
        .padding(.top, SRTokens.spacing(.one))
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: selectedID)
    }
}

private struct LegacyLiquidTabSurface: View {
    let reduceTransparency: Bool
    let increasedContrast: Bool
    let colorScheme: ColorScheme

    private var capsule: Capsule { Capsule(style: .continuous) }

    var body: some View {
        if reduceTransparency || increasedContrast {
            capsule
                .fill(SRTokens.color(.surfaceOpaqueFallback, scheme: colorScheme))
                .overlay {
                    capsule.stroke(
                        SRTokens.color(increasedContrast ? .borderHighContrast : .borderSubtle, scheme: colorScheme),
                        lineWidth: increasedContrast ? 2 : 1
                    )
                }
        } else {
            capsule
                .fill(.thinMaterial)
                .overlay {
                    capsule.stroke(SRTokens.color(.borderSubtle, scheme: colorScheme), lineWidth: 1)
                }
                .shadow(color: SRTokens.shadowColor(scheme: colorScheme), radius: 8, y: 3)
        }
    }
}

private struct LegacyLiquidTabButton: View {
    let item: LegacyLiquidTabItem
    let isSelected: Bool
    let compactHeight: Bool
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: action) {
            VStack(spacing: compactHeight ? 1 : 3) {
                ZStack(alignment: .topTrailing) {
                    Image(item.assetName, bundle: .main)
                        .resizable()
                        .renderingMode(.template)
                        .scaledToFit()
                        .frame(width: 24, height: 24)
                    if item.badgeCount > 0 {
                        LegacyTabBadge(count: item.badgeCount)
                            .offset(x: 8, y: -5)
                    }
                }
                Text(item.title)
                    .font(SRTokens.font(.badge))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(
                isSelected
                    ? SRTokens.color(.routePrimary, scheme: colorScheme)
                    : SRTokens.color(.textSecondary, scheme: colorScheme)
            )
            .frame(maxWidth: .infinity)
            .frame(minWidth: SRTokens.size(.hitMinimum), minHeight: SRTokens.size(.hitMinimum))
            .padding(.horizontal, SRTokens.spacing(.one))
            .background(
                isSelected ? SRTokens.color(.routePrimary, scheme: colorScheme).opacity(0.12) : .clear,
                in: RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous)
            )
            .overlay(alignment: .bottom) {
                Capsule()
                    .fill(isSelected ? SRTokens.color(.routePrimary, scheme: colorScheme) : .clear)
                    .frame(width: 18, height: 2)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.title)
        .accessibilityHint(item.accessibilityHint)
        .accessibilityValue(accessibilityValue)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var accessibilityValue: String {
        switch (isSelected, item.badgeCount) {
        case (true, 0): "Selected"
        case (false, 0): "Not selected"
        case (true, let count): "Selected, \(count) new items"
        case (false, let count): "\(count) new items"
        }
    }
}

private struct LegacyTabBadge: View {
    let count: Int

    var body: some View {
        Text(count > 99 ? "99+" : "\(count)")
            .font(.caption2.bold())
            .foregroundStyle(.white)
            .padding(.horizontal, 4)
            .frame(minWidth: 16, minHeight: 16)
            .background(.red, in: Capsule())
            .accessibilityHidden(true)
    }
}
