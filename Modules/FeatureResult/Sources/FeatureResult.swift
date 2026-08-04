import SwiftUI
import Observation
import AppCore
import DesignSystem
import AfterpaceBridge

public enum FeatureResultBoundary { public static let isBootstrap = false }

@MainActor @Observable
public final class ResultViewModel {
    public private(set) var exportAvailability: ExportAvailability = .unavailable
    public private(set) var exportMessage: String?
    private let exporter: any AfterpaceExporting
    public init(exporter: any AfterpaceExporting = UnavailableAfterpaceExporter()) { self.exporter = exporter }
    public func loadAvailability() async { exportAvailability = await exporter.availability() }
    public func export(_ result: ResultDisplayModel) async {
        do { _ = try await exporter.makeNormalizedExport(.init(distanceMeters: result.distanceMeters, durationSeconds: result.durationSeconds)); exportMessage = "Normalized export prepared." } catch { exportMessage = "Export is unavailable." }
    }
}

public struct DemoResultView: View {
    private let result: ResultDisplayModel
    private let onDone: () -> Void
    @State private var model = ResultViewModel()
    @Environment(\.colorScheme) private var colorScheme
    public init(result: ResultDisplayModel = .init(distanceMeters: 1_020, durationSeconds: 720, isDemo: true), onDone: @escaping () -> Void) { self.result = result; self.onDone = onDone }
    public var body: some View {
        ZStack {
            SRTokens.color(.backgroundCanvas, scheme: colorScheme).ignoresSafeArea()
            ResultRouteBackdrop()
            ScrollView {
                VStack(alignment: .leading, spacing: SRTokens.spacing(.six)) {
                    HStack { Text("RESULT / SHAPE 01").font(SRTokens.font(.badge)).tracking(1.6); Spacer(); SRBadge(kind: .demo, title: SRStrings.text("demo.badge"), accessibilityLabel: "Demo result").accessibilityIdentifier("result.demo") }
                        .foregroundStyle(SRTokens.color(.inkRoute, scheme: colorScheme))
                    VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
                        Text(SRStrings.text("result.title")).font(SRTokens.font(.display)).accessibilityIdentifier("result.title")
                        Text(SRStrings.localized("A route became a memory. Only its normalized shape can leave this device.", "하나의 코스가 기록이 되었습니다. 이 기기 밖으로 나갈 수 있는 것은 정규화된 모양뿐입니다."))
                            .font(SRTokens.font(.body)).foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
                    }
                    HStack(spacing: SRTokens.spacing(.three)) {
                        resultMetric(value: formattedDistance, label: SRStrings.localized("DISTANCE", "거리"))
                        resultMetric(value: "\(result.durationSeconds / 60):00", label: SRStrings.localized("TIME", "시간"))
                    }
                    SRCard(variant: .privacy, isTappable: false, accessibilityLabel: "Normalized share") {
                        VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                            SRPrivacyLabel(kind: .normalizedShare, title: "Normalized share", message: SRStrings.text("result.normalized"), accessibilityHint: "Original GPS is excluded").accessibilityIdentifier("privacy.preview")
                            HStack { privacyFact(icon: "location.slash.fill", text: SRStrings.localized("No raw GPS", "원본 GPS 없음")); privacyFact(icon: "person.2.fill", text: SRStrings.localized("Room-ready", "룸 공유 가능")) }
                        }
                    }
                    SRButton(title: result.isDemo ? SRStrings.localized("Sharing is off in Demo", "데모에서는 공유 안 함") : SRStrings.text("result.share"), systemImage: "person.3.fill", style: .secondary, isDisabled: result.isDemo, accessibilityHint: "Share normalized result only") {}
                    if let message = model.exportMessage { Text(message).font(SRTokens.font(.caption)).foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme)) }
                    SRButton(title: SRStrings.text("result.done"), systemImage: "arrow.right", size: .large, accessibilityHint: "Return to Create", action: onDone)
                    Text(SRStrings.localized("Demo creates no workout, no GPS history and no cloud activity.", "데모는 운동 기록, GPS 이력, 클라우드 활동을 만들지 않습니다."))
                        .font(SRTokens.font(.caption)).foregroundStyle(SRTokens.color(.textTertiary, scheme: colorScheme)).frame(maxWidth: .infinity).multilineTextAlignment(.center)
                }
                .frame(maxWidth: SRTokens.size(.contentMax), alignment: .leading)
                .padding(.horizontal, SRTokens.spacing(.five))
                .padding(.vertical, SRTokens.spacing(.six))
            }
        }
        .task { await model.loadAvailability() }
    }

    private var formattedDistance: String { result.distanceMeters >= 1_000 ? String(format: "%.2f km", result.distanceMeters / 1_000) : "\(Int(result.distanceMeters)) m" }

    private func resultMetric(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) { Text(value).font(SRTokens.font(.metricPrimary)); Text(label).font(SRTokens.font(.badge)).tracking(1) }
            .padding(SRTokens.spacing(.four)).frame(maxWidth: .infinity, alignment: .leading)
            .background(SRTokens.color(.surfacePrimary, scheme: colorScheme), in: RoundedRectangle(cornerRadius: SRTokens.radius(.card), style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: SRTokens.radius(.card), style: .continuous).stroke(SRTokens.color(.borderSubtle, scheme: colorScheme), lineWidth: 1))
    }

    private func privacyFact(icon: String, text: String) -> some View {
        Label(text, systemImage: icon).font(SRTokens.font(.caption)).foregroundStyle(SRTokens.color(.inkRoute, scheme: colorScheme)).frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ResultRouteBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme
    var body: some View {
        GeometryReader { proxy in
            Path { path in
                path.move(to: CGPoint(x: -20, y: proxy.size.height * 0.73))
                path.addCurve(to: CGPoint(x: proxy.size.width + 30, y: proxy.size.height * 0.26), control1: CGPoint(x: proxy.size.width * 0.65, y: proxy.size.height * 0.92), control2: CGPoint(x: proxy.size.width * 0.28, y: proxy.size.height * 0.08))
            }
            .stroke(SRTokens.color(.inkRouteSecondary, scheme: colorScheme).opacity(0.20), style: StrokeStyle(lineWidth: 38, lineCap: .round))
        }
        .ignoresSafeArea().accessibilityHidden(true)
    }
}
