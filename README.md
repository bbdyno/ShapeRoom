# ShapeRoom

![Version](https://img.shields.io/badge/version-0.1.0-5B4BFF)
![Build](https://img.shields.io/badge/build-1-222222)
![Platform](https://img.shields.io/badge/iOS-18.0%2B-000000?logo=apple)
![Swift](https://img.shields.io/badge/Swift-SwiftUI-F05138?logo=swift&logoColor=white)
![License](https://img.shields.io/badge/license-Apache--2.0-blue)

ShapeRoom은 도형을 달릴 수 있는 경로로 바꾸고, 기록을 프라이버시가
보호된 형태로 공유하는 iPhone 우선 GPS 아트 러닝 앱입니다. 현재 버전은
계정·위치 권한·네트워크 없이 전체 핵심 흐름을 체험할 수 있는 로컬 MVP입니다.

## App screenshots

| Onboarding | Create | Privacy-safe result |
|:--:|:--:|:--:|
| <img src="Documentation/Images/onboarding-welcome.png" width="240" alt="ShapeRoom onboarding"> | <img src="Documentation/Images/create-home.png" width="240" alt="ShapeRoom Create tab"> | <img src="Documentation/Images/demo-result.png" width="240" alt="ShapeRoom privacy-safe result"> |

## 현재 구현 범위

- 하트 Demo 도형 선택 → 경로 후보 → Demo Run → Result
- 입력이 같으면 결과도 같은 결정론적 Route/Shape 로직
- 기록 GPS 대신 정규화된 경로만 공유하는 Privacy Mask
- 초대 전용 최대 12명 Room, Challenge, Completion, Reaction 모델
- CloudKit/`CKShare` 어댑터와 오프라인 Mock 저장소
- Free/Pro/Precision Trial 정책 경계 및 Profile 전용 Paywall 진입
- 한국어/영어 문자열, 접근성 식별자, Reduce Motion 기반 디자인 시스템
- 모듈·통합·UI 자동 테스트와 xcresult 기반 실제 앱 스크린샷 증빙

## 구조

```mermaid
flowchart LR
    App["SwiftUI App"] --> Features["Onboarding · Create · Run · Rooms · Result · Profile"]
    Features --> Core["Domain · RouteCore · ShapeIntelligence · PrivacyKit"]
    Features --> Data["RoomData · CloudData · PurchaseKit"]
    Data --> CloudKit["CloudKit / CKShare boundary"]
    Tests["Unit · Integration · UI tests"] --> App
```

프로젝트는 하나의 Tuist workspace와 19개 독립 프레임워크로 구성됩니다.
제품 계약상 커스텀 서버는 없으며, 추후 필요해질 경우 별도 저장소에서
버전이 지정된 어댑터 계약으로 연결합니다.

## 요구 환경

| 항목 | 값 |
|---|---|
| App version | `0.1.0` |
| Build number | `1` |
| Deployment target | iOS `18.0+` |
| UI | SwiftUI |
| Project generator | Tuist |
| Bundle ID | `io.shaperoom.app` |

## 실행

```bash
tuist generate --no-open
open ShapeRoom.xcworkspace
```

Xcode에서 `ShapeRoom` 스킴과 iOS 18 이상 Simulator를 선택해 실행합니다.
첫 실행의 온보딩에서 Demo를 시작하거나 Create 탭에서 하트 Fixture를
선택하면 외부 서비스 없이 전체 흐름을 확인할 수 있습니다.

## 자동 검증

```bash
scripts/verification/verify_local_mvp.sh \
  --artifacts .notdone/proofs/SR-TEST-AUTOMATION-T01/artifacts
```

이 명령은 계약 스캔, Tuist 생성, 전체 스킴 build-for-testing,
test-without-building, Demo UI 흐름과 xcresult 첨부 무결성을 확인합니다.
인간 검증이나 외부 계정은 사용하지 않습니다.

## 주요 경로

| 경로 | 역할 |
|---|---|
| `App/` | 앱 진입점과 탭 구성 |
| `Modules/` | 기능·도메인·데이터 프레임워크 |
| `Tests/` | 통합 및 UI 테스트 |
| `Documentation/` | 제품·디자인·검증 계약 |
| `Harness/` | NotDone 작업 오케스트레이션 |
| `.notdone/proofs/` | 재현 가능한 자동 검증 증빙 |

## License

Copyright 2026 ShapeRoom contributors. Licensed under the
[Apache License 2.0](LICENSE).
