# 0단계 실현 가능성 확인 결과

환경: macOS 27.2.1, Xcode 27.2, xcodegen, Apple Development 서명(Team `NM989YJ9T8`)

| 항목 | 결과 | 쓴 함수·방법 | 비고 |
|---|---|---|---|
| 메뉴 막대 앱 뼈대 | 됨 | `project.yml`(xcodegen), SwiftUI `MenuBarExtra`, `INFOPLIST_KEY_LSUIElement` | 샌드박스 entitlement 없음, Dock 아이콘 없음 |
| 손쉬운 사용 권한 요청 | 됨 | `AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true])` | 처음 실행 때 시스템 안내 창이 뜨고, 시스템 설정 → 개인정보 보호 및 보안 → 손쉬운 사용에서 켜면 허용됨 |
| 재빌드 후 권한 유지 | 됨 | 같은 Bundle ID·Team으로 서명 | 소스를 바꿔 바이너리 해시가 달라진 재빌드 후에도 `trusted: true` 유지 |
| 모니터 배치 좌표·UUID 출력 | 됨 | `NSScreen.screens`, `CGDisplayCreateUUIDFromDisplayID`, `CGDisplayRotation` | 4대 모두 출력, 270° 회전 모니터는 frame이 세로(2160×3840)로 나옴 |
| 같은 모델(3280U) 2대 구분 | 됨 | UUID | 두 대의 UUID가 서로 다름 |
| 재연결·포트 변경 후 UUID 유지 | 됨(일부 미관찰) | UUID | 세 번 기록 모두 UUID 같음. 다시 연결된 것이 displayID 변경으로 확인된 모니터는 270° 3280U와 ZEUSLAP. 가로 3280U는 도크·허브를 거쳐 displayID가 바뀌지 않아 재연결이 관찰되지 않음 |

## 메모

- `kAXTrustedCheckOptionPrompt` 전역 상수 대신 같은 값의 문자열 키를 쓴다(Swift 6 언어 모드에서는 이 상수를 참조하면 "not concurrency-safe" 컴파일 오류가 난다).
- 권한 확인은 `open`으로 앱을 띄워서 한다. 터미널에서 실행 파일을 직접 돌리면 터미널 앱의 권한으로 판정될 수 있다.

## 모니터 기록 (2026-12-03)

좌표는 `NSScreen` 기준(왼쪽 아래 원점, 포인트 단위)이다.

| 모니터 | UUID | frame (x, y, w, h) | 회전 |
|---|---|---|---|
| 내장 디스플레이 | `37D8832A-2D66-02CA-B9F7-8F30A301B230` | (0, 0, 2048, 1326) | 0° |
| 3280U (2) 가로 | `F2B027D1-4013-481D-9CF4-73666F2D9B07` | (-3840, 0, 3840, 2160) | 0° |
| 3280U (1) 세로 | `EDFDAE59-97DB-4D2F-932F-F0E550B94614` | (-6000, -1110, 2160, 3840) | 270° |
| ZEUSLAP | `805EA9AB-73B9-4C83-8BA2-89E7C52EE9D1` | (-2560, -1600, 2560, 1600) | 0° |

- displayID는 재연결하면 바뀐다(3280U 세로 14→16, ZEUSLAP 15→17). 모니터를 기억할 때는 displayID가 아니라 UUID를 쓴다.
- 판정: 같은 모델도 UUID로 구분된다. 3단계 자동 복원의 모니터 식별은 UUID로 진행한다.
