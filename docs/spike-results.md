# 0단계 실현 가능성 확인 결과

환경: macOS 27.2.1, Xcode 27.2, xcodegen, Apple Development 서명(Team `NM989YJ9T8`), 모니터 4대(내장, 3280U 가로·세로 270°, ZEUSLAP), 2026-12-03

## 항목별 결과

번호는 계획서 7장 「할 일」 번호다. 결과는 됨·안 됨·조건부 셋 중 하나로 적는다.

| 번호 | 항목 | 결과 | 쓴 함수·방법 | 근거와 조건 |
|---|---|---|---|---|
| 1 | 메뉴 막대 앱 뼈대 | 됨 | `project.yml`(xcodegen), SwiftUI `MenuBarExtra`, `INFOPLIST_KEY_LSUIElement` | 샌드박스 entitlement 없음, Dock 아이콘 없음 |
| 2 | 손쉬운 사용 권한 요청 | 됨 | `AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true])` | 처음 실행 때 시스템 안내 창이 뜨고, 시스템 설정 → 개인정보 보호 및 보안 → 기기 제어 및 데이터 접근(macOS 27에서 손쉬운 사용 권한 목록의 이름)에서 켜면 허용됨. 이 프롬프트 없이 권한을 초기화한 뒤에도 목록에 PaneAtlas가 나옴 |
| 2 | 재빌드 후 권한 유지 | 됨 | 같은 Bundle ID·Team으로 서명 | 소스를 바꿔 바이너리 해시가 달라진 재빌드, 다른 워크트리 경로의 빌드 모두 `trusted: true` 유지 |
| 3 | 모니터 배치 좌표·UUID | 됨 | `NSScreen.screens`, `CGDisplayCreateUUIDFromDisplayID`, `CGDisplayRotation` | 4대 모두 출력. 270° 회전 모니터는 frame이 세로(2160×3840)로 나옴 |
| 3 | 같은 모델(3280U) 2대 구분 | 됨 | UUID | 두 대의 UUID가 서로 다름 |
| 3 | 다시 연결한 뒤 UUID 유지 | 됨 | UUID | displayID가 바뀐 것으로 재연결이 확인된 세로 3280U·ZEUSLAP의 UUID가 그대로 |
| 3 | 포트를 바꾼 뒤 UUID 유지 | 조건부(미확인) | UUID | 두 3280U의 포트를 맞바꾼 결과는 관찰되지 않음. 가로 3280U는 도크·허브를 거쳐 displayID가 바뀌지 않았음 |
| 4 | 현재 Space 창 목록(쌓임 순서) | 됨 | `CGWindowListCopyWindowInfo(.optionOnScreenOnly, .excludeDesktopElements)`, layer 0만 | 앞에서부터 순서대로 나옴. `kCGWindowName`(창 제목)은 화면 기록 권한이 없어 모두 비어 있음 |
| 4 | AX 창과 CGWindowID 연결 | 됨 | `_AXUIElementGetWindow`(비공개) | 30개 중 30개 연결. 창 제목은 AX `kAXTitleAttribute`로 얻음(손쉬운 사용 권한만으로 됨) |
| 5 | AX로 다른 모니터 이동 | 됨 | `kAXPositionAttribute`·`kAXSizeAttribute` 설정 | 네 모니터 모두 목표 좌표대로 옮겨짐. 세로 모니터보다 넓은 창(3840)도 크기 그대로 놓임 |
| 5 | AX로 반 화면·전체 | 됨 | `visibleFrame` 기준 계산 후 AX 좌표로 변환 | 가로 3280U, 세로 3280U(1080×3810, 2160×3810) 모두 목표와 결과가 같음 |
| 6 | 모니터별 Space 목록·현재 Space | 됨 | `CGSCopyManagedDisplaySpaces(CGSMainConnectionID())`(비공개) | 모니터마다 `Display Identifier`(모니터 UUID), `Current Space`, `Spaces` 배열. Space는 `ManagedSpaceID`·`type`·`uuid` |
| 6 | 전체 화면 Space와 그 앱 | 됨 | 같은 함수, Space의 `type == 4`와 `pid` | 일반 데스크탑은 `type 0`이고 `pid`가 없음 |
| 6 | 「디스플레이마다 별도의 Spaces 사용」 | 됨 | `defaults read com.apple.spaces spans-displays` | 키가 없음 = 기본값 false = 별도 Spaces 켜짐 |
| 7 | 데스크탑 전환(기본 애니메이션) | 조건부 | ⌃숫자 키 이벤트 합성(`CGEvent`, `.cghidEventTap`) | 시스템 설정 → 키보드 단축키 → Mission Control의 「데스크탑 n으로 전환」을 켜야 함(이 Mac은 꺼져 있었음). 켠 뒤 ⌃1~⌃4가 해당 데스크탑으로 넘어가고 기본 밀기 애니메이션이 나옴. 앱 메뉴에서도 확인 |
| 7 | 전체 화면 Space 전환 | 조건부 | `NSRunningApplication.activate()` | 창이 전체 화면 하나뿐인 앱(TextEdit)은 넘어감(셸과 앱 메뉴 모두 확인). Finder처럼 현재 Space에도 창이 있는 앱은 넘어가지 않음 |
| 8 | 창을 다른 Space로 이동: SkyLight 함수 | 안 됨 | `CGSMoveWindowsToManagedSpace`, `CGSAddWindowsToSpaces`+`CGSRemoveWindowsFromSpaces` | 다른 앱(TextEdit) 창에 호출해도 `CGSCopySpacesForWindows` 결과가 그대로. 오류도 돌려주지 않음 |
| 8 | 창을 다른 Space로 이동: 붙잡은 채 전환 | 조건부 | 제목 막대에 마우스 누름·끌기 합성 → ⌃숫자 합성 → 마우스 놓기 | 같은 모니터의 Space 1↔3을 두 번 왕복 성공. ⌃숫자 단축키가 켜져 있어야 함. 그 모니터도 목표 Space로 함께 넘어가고 포인터가 움직임. 셸에서 앞에 있는 창으로만 시험했고, 다른 모니터의 Space로 옮기는 경우는 시험하지 않음 |
| 9 | ⌘ 두 번 누르기 전역 감지 | 됨 | `NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged)`, 0.3초 간격 | 실제 키보드와 합성 이벤트 모두 감지. ⌘C를 두 번 눌러도 감지됨(다른 키와 함께 누른 것을 거르지 않음) |
| 9 | 감지에 필요한 권한 | 됨 | `IOHIDCheckAccess(kIOHIDRequestTypeListenEvent)` | 입력 모니터링 권한을 따로 요청하지 않았고 확인 결과는 `Granted`(0). 손쉬운 사용 허용 상태에서 확인했고, 손쉬운 사용 없이 되는지는 시험하지 않음 |

## 판정

계획서 7장 「판정」 기준에 대한 결과다.

- **열거(6번)·전환(7번).** 둘 다 된다. 전환은 단축키 설정과 전체 화면 앱의 창 배치에 따라 조건부다. 데스크탑 타일과 전환을 1단계에서 뺄 이유는 없다.
- **다른 Space로 이동(8번).** SkyLight 함수는 안 되고, 붙잡은 채 전환하는 방법은 된다. 2단계 「다른 Space로 이동」을 보류 목록으로 옮기지 않는다.
- **같은 모델 모니터 식별.** UUID로 구분된다. 3단계 자동 복원은 UUID로 진행한다. 포트를 맞바꾼 뒤에도 유지되는지는 3단계를 시작하기 전에 확인한다.

## 메모

- `kAXTrustedCheckOptionPrompt` 전역 상수 대신 같은 값의 문자열 키를 쓴다(Swift 6 언어 모드에서는 이 상수를 참조하면 "not concurrency-safe" 컴파일 오류가 난다).
- 권한 확인은 `open`으로 앱을 띄워서 한다. 터미널에서 실행 파일을 직접 돌리면 터미널 앱의 권한으로 판정될 수 있다.
- AX 좌표는 주 모니터 왼쪽 위가 원점이고 y가 아래로 커진다. NSScreen은 왼쪽 아래 원점이다. `axY = 주 모니터 높이 - (nsY + 높이)`로 바꾼다.
- 맨 앞 앱의 포커스 창(`kAXFocusedWindowAttribute`)을 대상으로 하면 어긋날 수 있다. Finder는 데스크탑을 포커스 창으로 돌려줄 때가 있고(8048×4330, 옮길 수 없음), 창이 없는 모니터의 메뉴 막대를 누르면 맨 앞 앱이 바뀐다. 1단계는 포커스 창이 아니라 지도에서 고른 창(CGWindowID → AX 연결)을 옮긴다.
- 「데스크탑 n」 번호는 모든 모니터에 걸쳐 `CGSCopyManagedDisplaySpaces` 순서대로 일반 데스크탑만 센다(전체 화면 Space는 세지 않음). 데스크탑 5개 상태에서 ⌃1~⌃4를 확인했다. 이때 시스템 설정에 정의된 단축키는 1~6이었고, 데스크탑이 7개 이상일 때는 시험하지 않았다.
- 다른 Space에 있는 창은 AX `kAXWindowsAttribute`에 나오지 않는다. 그래서 전체 화면 창을 AX로 올려(`kAXRaiseAction`) 넘어가는 방법은 쓸 수 없다. 전체 화면 창은 스크립트(Finder `close`)로도 닫히지 않는다(-10010).
- `CGSCopyManagedDisplaySpaces` 등 `CGS*` 함수는 CoreGraphics.tbd에 있어 앱(AppKit 링크)에서는 그대로 링크된다. Foundation만 쓰는 스크립트는 CoreGraphics를 링크하지 않아 링크 오류가 난다.
- ⌘ 두 번 감지에서 ⌘C·⌘V처럼 ⌘와 함께 누른 다른 키를 거르려면 그 사이의 keyDown도 봐야 한다.
- `NSEvent.addGlobalMonitorForEvents`를 `App.init`(앱 실행 완료 전)에서 등록하면 앱이 마우스·키 이벤트를 전혀 받지 못한다(창 버튼이 눌리지 않음, 1단계 #8에서 재현). `applicationDidFinishLaunching` 뒤에 등록한다.
- `Logger`의 `.info` 로그는 메모리에만 남아 금방 지워진다. 나중에 읽어야 하는 실측 로그는 `.notice`로 남긴다.
- 메뉴 막대의 「모니터 정보 기록」「창 목록 기록」「맨 앞 창 → …」「Space 목록 기록」「Space 전환」은 0단계 확인용이다.

## 모니터 기록

좌표는 `NSScreen` 기준(왼쪽 아래 원점, 포인트 단위)이다.

| 모니터 | UUID | frame (x, y, w, h) | 회전 |
|---|---|---|---|
| 내장 디스플레이 | `37D8832A-2D66-02CA-B9F7-8F30A301B230` | (0, 0, 2048, 1326) | 0° |
| 3280U (2) 가로 | `F2B027D1-4013-481D-9CF4-73666F2D9B07` | (-3840, 0, 3840, 2160) | 0° |
| 3280U (1) 세로 | `EDFDAE59-97DB-4D2F-932F-F0E550B94614` | (-6000, -1110, 2160, 3840) | 270° |
| ZEUSLAP | `805EA9AB-73B9-4C83-8BA2-89E7C52EE9D1` | (-2560, -1600, 2560, 1600) | 0° |

displayID는 재연결하면 바뀐다(3280U 세로 14→16, ZEUSLAP 15→17). 모니터를 기억할 때는 displayID가 아니라 UUID를 쓴다.
