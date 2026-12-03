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
| 현재 Space 창 목록(쌓임 순서) | 됨 | `CGWindowListCopyWindowInfo(.optionOnScreenOnly, .excludeDesktopElements)`, layer 0만 | 앞에서부터 순서대로 나옴. `kCGWindowName`(창 제목)은 화면 기록 권한이 없어 모두 비어 있음 |
| AX 창 ↔ CGWindowID 연결 | 됨 | `_AXUIElementGetWindow`(비공개, `System/SkyLight.swift`) | 30개 중 30개 연결. 창 제목은 AX `kAXTitleAttribute`로 얻음(손쉬운 사용 권한만으로 됨) |
| AX로 다른 모니터 이동 | 됨 | `kAXPositionAttribute`·`kAXSizeAttribute` 설정 | 네 모니터 모두 목표 좌표대로 옮겨짐. 세로 모니터보다 넓은 창(3840)도 크기 그대로 놓임 |
| AX로 반 화면·전체 | 됨 | `visibleFrame` 기준 계산 후 AX 좌표로 변환 | 가로 3280U, 세로 3280U(1080×3810, 2160×3810) 모두 목표와 결과가 같음 |
| 모니터별 Space 목록·현재 Space | 됨 | `CGSCopyManagedDisplaySpaces(CGSMainConnectionID())`(비공개, `System/SkyLight.swift`) | 모니터마다 `Display Identifier`(모니터 UUID), `Current Space`, `Spaces` 배열. Space는 `ManagedSpaceID`·`type`·`uuid` |
| 전체 화면 Space와 그 앱 | 됨 | 같은 함수, Space의 `type == 4`와 `pid` | 일반 데스크탑은 `type 0`이고 `pid`가 없음 |
| 「디스플레이마다 별도의 Spaces 사용」 | 켜짐 | `defaults read com.apple.spaces spans-displays` | 키가 없으면 기본값(false = 별도 Spaces 켜짐) |
| 데스크탑 전환(기본 애니메이션) | 됨(조건부) | ⌃숫자 키 이벤트 합성(`CGEvent`, `.cghidEventTap`) | 시스템 설정 → 키보드 단축키 → Mission Control의 「데스크탑 n으로 전환」을 켜야 함(기본 꺼짐, 1~6만 정의됨). 손쉬운 사용 권한으로 이벤트 게시 가능. 기본 밀기 애니메이션 나옴 |
| 전체 화면 Space 전환 | 됨(조건부) | `NSRunningApplication.activate()` | 창이 전체 화면 하나뿐인 앱(TextEdit)은 넘어감. Finder처럼 현재 Space에도 창이 있는 앱은 넘어가지 않음 |
| 창을 다른 Space로 이동: SkyLight 함수 | 안 됨 | `CGSMoveWindowsToManagedSpace`, `CGSAddWindowsToSpaces`+`CGSRemoveWindowsFromSpaces` | 다른 앱(TextEdit) 창에 호출해도 `CGSCopySpacesForWindows` 결과가 그대로. 오류도 돌려주지 않음 |
| 창을 다른 Space로 이동: 붙잡은 채 전환 | 됨 | 제목 막대에 마우스 누름·끌기 합성 → ⌃숫자 합성 → 마우스 놓기 | 같은 모니터의 Space 1↔3을 두 번 왕복 성공. 그 모니터도 목표 Space로 함께 넘어가고, 시험 동안 포인터가 움직임 |
| ⌘ 두 번 누르기 전역 감지 | 됨 | `NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged)`, 0.3초 간격 | 실제 키보드와 합성 이벤트 모두 감지. ⌘C를 두 번 눌러도 감지됨(다른 키와 함께 누른 것을 거르지 않음) |
| 감지에 필요한 권한 | 손쉬운 사용만 | `IOHIDCheckAccess(kIOHIDRequestTypeListenEvent)` | 입력 모니터링 권한을 따로 요청하지 않았고 확인 결과는 `Granted`(0). 손쉬운 사용 허용 상태에서 확인했고, 손쉬운 사용 없이 되는지는 시험하지 않음 |

## 메모

- `kAXTrustedCheckOptionPrompt` 전역 상수 대신 같은 값의 문자열 키를 쓴다(Swift 6 언어 모드에서는 이 상수를 참조하면 "not concurrency-safe" 컴파일 오류가 난다).
- 권한 확인은 `open`으로 앱을 띄워서 한다. 터미널에서 실행 파일을 직접 돌리면 터미널 앱의 권한으로 판정될 수 있다.
- AX 좌표는 주 모니터 왼쪽 위가 원점이고 y가 아래로 커진다. NSScreen은 왼쪽 아래 원점이다. `axY = 주 모니터 높이 - (nsY + 높이)`로 바꾼다.
- 맨 앞 앱의 포커스 창(`kAXFocusedWindowAttribute`)을 대상으로 하면 어긋날 수 있다. Finder는 데스크탑을 포커스 창으로 돌려줄 때가 있고(8048×4330, 옮길 수 없음), 창이 없는 모니터의 메뉴 막대를 누르면 맨 앞 앱이 바뀐다. 1단계는 포커스 창이 아니라 지도에서 고른 창(CGWindowID → AX 연결)을 옮긴다.
- `Logger`의 `.info` 로그는 메모리에만 남아 금방 지워진다. 나중에 읽어야 하는 실측 로그는 `.notice`로 남긴다.
- 「데스크탑 n」 번호는 모든 모니터에 걸쳐 `CGSCopyManagedDisplaySpaces` 순서대로 일반 데스크탑만 센다(전체 화면 Space는 세지 않음). 내장 모니터 데스크탑 2개 다음의 ⌃3이 세로 3280U의 데스크탑으로 넘어감을 확인했다. 숫자 단축키는 1~6만 정의돼 있어 데스크탑이 6개를 넘으면 이 방법으로는 갈 수 없다.
- 다른 Space에 있는 창은 AX `kAXWindowsAttribute`에 나오지 않는다. 그래서 전체 화면 창을 AX로 올려(`kAXRaiseAction`) 넘어가는 방법은 쓸 수 없다. 전체 화면 창은 스크립트(Finder `close`)로도 닫히지 않는다(-10010).
- `CGSCopyManagedDisplaySpaces`·`CGSMainConnectionID`는 CoreGraphics.tbd에 있어 앱(AppKit 링크)에서는 그대로 링크된다. Foundation만 쓰는 스크립트는 CoreGraphics를 링크하지 않아 링크 오류가 난다.
- 판정(창을 다른 Space로 이동): SkyLight 함수는 안 되고, 붙잡은 채 전환하는 방법은 된다. 2단계 「다른 Space로 이동」은 이 방법으로 구현할 수 있다. ⌃숫자 단축키가 켜져 있어야 하고, 다른 모니터의 Space로 옮기는 경우는 시험하지 않았다.
- ⌘ 두 번 감지에서 ⌘C·⌘V처럼 ⌘와 함께 누른 다른 키를 거르려면 그 사이의 keyDown도 봐야 한다. 1단계 호출 키 이슈에서 처리한다.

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
