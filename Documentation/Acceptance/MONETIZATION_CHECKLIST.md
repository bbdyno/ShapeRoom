# Monetization Checklist

StoreKit 2 is composed through `StoreKitPurchaseProvider`, transaction observation starts on use, and project quota storage is durable per installation. No acceptance status is claimed without tests.

| ID | Category | Requirement | Status | Implementation path | Test path | Proof path | Blocking reason | Owner | Last verified commit |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| MON-001 | StoreKit | StoreKit 2 product loading | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-002 | StoreKit | localized price 표시 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-003 | StoreKit | 월간 Pro | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-004 | StoreKit | 연간 Pro | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-005 | StoreKit | 구매 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-006 | StoreKit | 구매 복원 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-007 | StoreKit | current entitlement 확인 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-008 | StoreKit | transaction update 관찰 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-009 | StoreKit | pending purchase 처리 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-010 | StoreKit | active 처리 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-011 | StoreKit | grace period 처리 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-012 | StoreKit | billing retry 처리 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-013 | StoreKit | expired 처리 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-014 | StoreKit | revoked 처리 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-015 | StoreKit | refunded 처리 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-016 | StoreKit | 구독 관리 화면 진입 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-FREE-001 | Free | 월 4개 Standard RouteProject | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-FREE-002 | Free | 성공 프로젝트만 차감 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-FREE-003 | Free | 실패 미차감 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-FREE-004 | Free | 취소 미차감 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-FREE-005 | Free | validator fail 미차감 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-FREE-006 | Free | 프로젝트당 기본 refinement 3회 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-FREE-007 | Free | Follow 무제한 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-FREE-008 | Free | 방 참여 무제한 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-FREE-009 | Free | 활성 방 1개 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-FREE-010 | Free | 방 최대 12명 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-FREE-011 | Free | Guest Pass 사용 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-FREE-012 | Free | 첫 Precision Preview 1회 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PRO-001 | Pro | 월 60개 Standard | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PRO-002 | Pro | 월 30개 Precision | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PRO-003 | Pro | 후보 3~5개 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PRO-004 | Pro | 자연어 입력 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PRO-005 | Pro | 이미지 입력 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PRO-006 | Pro | 사용자 지정 거리 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PRO-007 | Pro | Canvas Finder 확장 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PRO-008 | Pro | Fork | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PRO-009 | Pro | 구간 재생성 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PRO-010 | Pro | anchor 고정 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PRO-011 | Pro | 활성 방 최대 10개 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PRO-012 | Pro | 예약 미션 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PRO-013 | Pro | 반복 미션 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PRO-014 | Pro | Guest Pass 미션 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PRO-015 | Pro | 고급 리캡 | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PRO-016 | Pro | AFTERPACE export | IMPLEMENTING | Modules/PurchaseKit | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PAY-001 | Paywall | 첫 실행 시 paywall 없음 | IMPLEMENTING | Modules/PurchaseKit, Modules/FeaturePaywall | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PAY-002 | Paywall | 첫 성공 코스 전 paywall 없음 | IMPLEMENTING | Modules/PurchaseKit, Modules/FeaturePaywall | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PAY-003 | Paywall | Follow 전에 paywall 없음 | IMPLEMENTING | Modules/PurchaseKit, Modules/FeaturePaywall | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PAY-004 | Paywall | 방 초대 수락 전에 paywall 없음 | IMPLEMENTING | Modules/PurchaseKit, Modules/FeaturePaywall | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PAY-005 | Paywall | HealthKit 연결 전에 paywall 없음 | IMPLEMENTING | Modules/PurchaseKit, Modules/FeaturePaywall | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PAY-006 | Paywall | 신고·차단 전에 paywall 없음 | IMPLEMENTING | Modules/PurchaseKit, Modules/FeaturePaywall | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PAY-007 | Paywall | 5번째 개인 프로젝트에서 context paywall | IMPLEMENTING | Modules/PurchaseKit, Modules/FeaturePaywall | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PAY-008 | Paywall | Precision 선택 시 context paywall | IMPLEMENTING | Modules/PurchaseKit, Modules/FeaturePaywall | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PAY-009 | Paywall | 이미지·자연어 입력 시 context paywall | IMPLEMENTING | Modules/PurchaseKit, Modules/FeaturePaywall | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PAY-010 | Paywall | Fork 시 context paywall | IMPLEMENTING | Modules/PurchaseKit, Modules/FeaturePaywall | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PAY-011 | Paywall | 두 번째 방 생성 시 context paywall | IMPLEMENTING | Modules/PurchaseKit, Modules/FeaturePaywall | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-PAY-012 | Paywall | 고급 리캡 시 context paywall | IMPLEMENTING | Modules/PurchaseKit, Modules/FeaturePaywall | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-EXP-001 | Expiration | Pro 만료 후 기존 코스 유지 | IMPLEMENTING | Modules/PurchaseKit, Modules/RoomData | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-EXP-002 | Expiration | Pro 만료 후 완주 기록 유지 | IMPLEMENTING | Modules/PurchaseKit, Modules/RoomData | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-EXP-003 | Expiration | Pro 만료 후 기존 방 유지 | IMPLEMENTING | Modules/PurchaseKit, Modules/RoomData | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-EXP-004 | Expiration | 진행 중 미션 유지 | IMPLEMENTING | Modules/PurchaseKit, Modules/RoomData | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-EXP-005 | Expiration | 읽기·참여 유지 | IMPLEMENTING | Modules/PurchaseKit, Modules/RoomData | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-EXP-006 | Expiration | 신규 Precision만 제한 | IMPLEMENTING | Modules/PurchaseKit, Modules/RoomData | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-EXP-007 | Expiration | 신규 Fork만 제한 | IMPLEMENTING | Modules/PurchaseKit, Modules/RoomData | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-EXP-008 | Expiration | 신규 예약 미션만 제한 | IMPLEMENTING | Modules/PurchaseKit, Modules/RoomData | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
| MON-EXP-009 | Expiration | 재구독 시 설정 복구 | IMPLEMENTING | Modules/PurchaseKit, Modules/RoomData | Not run | Not run | Verification intentionally omitted | Implementation | Not verified |
