import Foundation
import Observation

public enum AppCoreBoundary { public static let isBootstrap = false }

public enum AppTab: String, CaseIterable, Codable, Hashable, Sendable {
    case create, run, rooms, profile

    public var titleKey: String { "tab.\(rawValue)" }
}

public enum AppPresentationError: String, Codable, Equatable, Sendable {
    case invalidInput, unavailable, offline, cancelled, operationFailed
}

public enum RestrictionReason: String, Codable, Equatable, Sendable {
    case locationDenied, locationUnavailable, iCloudUnavailable, entitlementUnavailable, quota, capabilityUnavailable
}

public enum PresentationState<Value: Sendable>: Sendable {
    case idle, loading, content(Value), empty, offline, restricted(RestrictionReason), error(AppPresentationError), success
}

public enum RunLaunch: String, Codable, Hashable, Sendable { case demo, saved, received, room }
public enum AppRoute: Hashable, Sendable { case create, run(RunLaunch), rooms, profile }

public struct AppNavigationState: Sendable {
    public var selectedTab: AppTab
    public var activeRoute: AppRoute?
    public init(selectedTab: AppTab = .create, activeRoute: AppRoute? = nil) {
        self.selectedTab = selectedTab
        self.activeRoute = activeRoute
    }
}

public struct RouteDisplayModel: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let titleKey: String
    public let distanceMeters: Double
    public let shapeScore: Int
    public let isDemo: Bool
    public init(id: UUID = UUID(), titleKey: String, distanceMeters: Double, shapeScore: Int, isDemo: Bool) {
        self.id = id; self.titleKey = titleKey; self.distanceMeters = distanceMeters; self.shapeScore = shapeScore; self.isDemo = isDemo
    }
}

public struct ResultDisplayModel: Equatable, Sendable {
    public let distanceMeters: Double
    public let durationSeconds: Int
    public let normalizedOnly: Bool
    public let isDemo: Bool
    public init(distanceMeters: Double, durationSeconds: Int, normalizedOnly: Bool = true, isDemo: Bool = false) {
        self.distanceMeters = distanceMeters; self.durationSeconds = durationSeconds; self.normalizedOnly = normalizedOnly; self.isDemo = isDemo
    }
}

public enum GlobalModal: Int, Identifiable, Sendable {
    case hint = 1, paywall = 2, importPreview = 3, recoverableError = 4, systemPermission = 5, safety = 6
    public var id: Int { rawValue }
}

@MainActor @Observable
public final class AppCoordinator {
    public private(set) var navigation = AppNavigationState()
    public private(set) var modal: GlobalModal?
    public private(set) var lastResult: ResultDisplayModel?

    public init() {}

    public func select(_ tab: AppTab) {
        if navigation.selectedTab == tab { navigation.activeRoute = nil }
        navigation.selectedTab = tab
    }

    public func launchDemo() {
        navigation.selectedTab = .run
        navigation.activeRoute = .run(.demo)
    }

    public func show(result: ResultDisplayModel) {
        lastResult = result
        navigation.selectedTab = .run
        navigation.activeRoute = .run(.demo)
    }

    public func present(_ candidate: GlobalModal) {
        guard modal == nil || candidate.rawValue > (modal?.rawValue ?? 0) else { return }
        modal = candidate
    }

    public func dismissModal() { modal = nil }
}

public enum SRStrings {
    private static let english: [String: String] = [
        "tab.create": "Create", "tab.run": "Run", "tab.rooms": "Rooms", "tab.profile": "Me",
        "demo.badge": "DEMO", "demo.start": "Start Demo", "demo.finish": "End Demo", "demo.noRecording": "No activity is being recorded.",
        "onboarding.welcome": "Welcome to ShapeRoom", "onboarding.sample": "Choose a sample shape", "onboarding.preview": "Preview your first route", "onboarding.success": "Demo complete", "onboarding.privacy": "Privacy comes first", "next": "Next", "continue": "Continue",
        "create.title": "Make a shape run", "create.current": "Current location", "create.search": "Search an area", "create.mapCenter": "Use map center", "create.pin": "Drop a pin", "create.heart": "Heart template", "create.generate": "Generate routes", "create.candidates": "Route candidates", "create.detail": "Route detail", "create.local": "Original GPS stays on this iPhone.", "create.standardQuota": "Standard quota",
        "run.title": "Run", "run.live": "Live run", "run.primer": "Live running uses location only after you choose Start live.", "run.notNow": "Not now", "run.startLive": "Start live", "run.ready": "Ready", "run.active": "Active", "run.offRoute": "Off-route example", "run.pause": "Pause", "run.resume": "Resume", "run.end": "End Demo",
        "result.title": "Result", "result.normalized": "Only a normalized preview can be shared. Original GPS is excluded.", "result.done": "Done", "result.partial": "Partial result", "result.share": "Share normalized preview",
        "rooms.title": "Private rooms", "rooms.safety": "Invitation-only. No public discovery, chat, or live member location.", "rooms.empty": "No rooms yet", "rooms.offline": "Rooms are offline", "rooms.icloud": "iCloud is unavailable", "rooms.challenge": "Weekend Heart mission", "rooms.guest": "Guest Route Pass", "rooms.report": "Report", "rooms.block": "Block", "rooms.recap": "Recap is revealed after completion", "rooms.reaction": "React", "rooms.confirmReport": "Report this member locally?", "rooms.confirmBlock": "Block this member locally?",
        "profile.title": "Me", "profile.history": "History", "profile.empty": "No local history yet", "profile.quota": "Plan and quota", "profile.delete": "Delete local data", "profile.deleteConfirm": "This removes local ShapeRoom data from this iPhone.", "profile.afterpace": "AFTERPACE", "profile.afterpaceUnavailable": "AFTERPACE is unavailable until its companion app is connected.",
        "paywall.title": "ShapeRoom Pro", "paywall.dismiss": "Not now", "paywall.free": "Free download", "paywall.monthly": "Monthly", "paywall.annual": "Annual", "paywall.founding": "Founding first year", "paywall.purchase": "Continue with Pro", "paywall.unavailable": "Purchases are unavailable right now.", "retry": "Retry", "cancel": "Cancel", "done": "Done"
    ]
    private static let korean: [String: String] = [
        "tab.create": "만들기", "tab.run": "달리기", "tab.rooms": "룸", "tab.profile": "나",
        "demo.badge": "데모", "demo.start": "데모 시작", "demo.finish": "데모 종료", "demo.noRecording": "활동은 기록되지 않습니다.",
        "onboarding.welcome": "ShapeRoom에 오신 것을 환영합니다", "onboarding.sample": "샘플 모양을 선택하세요", "onboarding.preview": "첫 경로를 미리 보세요", "onboarding.success": "데모 완료", "onboarding.privacy": "개인정보를 먼저 생각합니다", "next": "다음", "continue": "계속",
        "create.title": "모양 러닝 만들기", "create.current": "현재 위치", "create.search": "지역 검색", "create.mapCenter": "지도 중심 사용", "create.pin": "핀 놓기", "create.heart": "하트 템플릿", "create.generate": "경로 만들기", "create.candidates": "경로 후보", "create.detail": "경로 상세", "create.local": "원본 GPS는 이 iPhone에만 저장됩니다.", "create.standardQuota": "Standard 할당량",
        "run.title": "달리기", "run.live": "실시간 러닝", "run.primer": "실시간 러닝은 시작을 선택한 뒤에만 위치를 사용합니다.", "run.notNow": "나중에", "run.startLive": "실시간 시작", "run.ready": "준비", "run.active": "진행 중", "run.offRoute": "경로 이탈 예시", "run.pause": "일시 정지", "run.resume": "재개", "run.end": "데모 종료",
        "result.title": "결과", "result.normalized": "정규화된 미리보기만 공유할 수 있습니다. 원본 GPS는 제외됩니다.", "result.done": "완료", "result.partial": "부분 결과", "result.share": "정규화 미리보기 공유",
        "rooms.title": "비공개 룸", "rooms.safety": "초대 전용입니다. 공개 탐색, 채팅, 실시간 멤버 위치가 없습니다.", "rooms.empty": "아직 룸이 없습니다", "rooms.offline": "룸이 오프라인입니다", "rooms.icloud": "iCloud를 사용할 수 없습니다", "rooms.challenge": "주말 하트 미션", "rooms.guest": "게스트 경로 패스", "rooms.report": "신고", "rooms.block": "차단", "rooms.recap": "완료 후 리캡이 공개됩니다", "rooms.reaction": "반응", "rooms.confirmReport": "이 멤버를 로컬로 신고할까요?", "rooms.confirmBlock": "이 멤버를 로컬로 차단할까요?",
        "profile.title": "나", "profile.history": "기록", "profile.empty": "로컬 기록이 없습니다", "profile.quota": "요금제와 할당량", "profile.delete": "로컬 데이터 삭제", "profile.deleteConfirm": "이 iPhone의 로컬 ShapeRoom 데이터를 삭제합니다.", "profile.afterpace": "AFTERPACE", "profile.afterpaceUnavailable": "동반 앱이 연결될 때까지 AFTERPACE를 사용할 수 없습니다.",
        "paywall.title": "ShapeRoom Pro", "paywall.dismiss": "나중에", "paywall.free": "무료 다운로드", "paywall.monthly": "월간", "paywall.annual": "연간", "paywall.founding": "파운딩 첫해", "paywall.purchase": "Pro 계속하기", "paywall.unavailable": "지금은 구매를 사용할 수 없습니다.", "retry": "다시 시도", "cancel": "취소", "done": "완료"
    ]

    public static func text(_ key: String, locale: String = Locale.current.language.languageCode?.identifier ?? "en") -> String {
        (locale.hasPrefix("ko") ? korean : english)[key] ?? english[key] ?? key
    }
    public static func localized(_ english: String, _ korean: String, locale: String = Locale.current.language.languageCode?.identifier ?? "en") -> String {
        locale.hasPrefix("ko") ? korean : english
    }
}
