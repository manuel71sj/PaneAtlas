# 0단계 실현 가능성 확인 결과

환경: macOS 27.2.1, Xcode 27.2, xcodegen, Apple Development 서명(Team `NM989YJ9T8`)

| 항목 | 결과 | 쓴 함수·방법 | 비고 |
|---|---|---|---|
| 메뉴 막대 앱 뼈대 | 됨 | `project.yml`(xcodegen), SwiftUI `MenuBarExtra`, `INFOPLIST_KEY_LSUIElement` | 샌드박스 entitlement 없음, Dock 아이콘 없음 |
| 손쉬운 사용 권한 요청 | 됨 | `AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true])` | 처음 실행 때 시스템 안내 창이 뜨고, 시스템 설정 → 개인정보 보호 및 보안 → 손쉬운 사용에서 켜면 허용됨 |
| 재빌드 후 권한 유지 | 됨 | 같은 Bundle ID·Team으로 서명 | 소스를 바꿔 바이너리 해시가 달라진 재빌드 후에도 `trusted: true` 유지 |

## 메모

- `kAXTrustedCheckOptionPrompt` 전역 상수 대신 같은 값의 문자열 키를 쓴다(Swift 6 언어 모드에서는 이 상수를 참조하면 "not concurrency-safe" 컴파일 오류가 난다).
- 권한 확인은 `open`으로 앱을 띄워서 한다. 터미널에서 실행 파일을 직접 돌리면 터미널 앱의 권한으로 판정될 수 있다.
