# PaneAtlas

여러 모니터의 창과 데스크탑(Space)을 한 장의 지도로 보고, 끌어서 옮기는 macOS 메뉴 막대 앱이다.

## 설치

### 릴리즈 받기

1. [Releases](https://github.com/manuel71sj/PaneAtlas/releases)에서 `PaneAtlas-vX.Y.Z.zip`을 받아 푼다.
2. `PaneAtlas.app`을 응용 프로그램 폴더(`/Applications`)로 옮긴다.
3. 아래 「격리 해제」를 한 뒤 실행한다.

새 버전으로 바꿀 때도 격리 해제를 다시 하고, 손쉬운 사용 목록에서 PaneAtlas를 지운 뒤 다시 추가한다.

### 격리 해제 (Gatekeeper 우회)

> [!IMPORTANT]
> 릴리즈 앱은 Apple 공증 없이 ad-hoc 서명만 되어 있다. 인터넷에서 받은 파일에는 격리 표시(`com.apple.quarantine`)가 붙어, 그대로 열면 「Apple이 확인할 수 없음」 또는 「손상되었기 때문에 열 수 없음」 경고가 뜨고 실행되지 않는다.

터미널에서 격리 표시를 지운다.

```bash
xattr -dr com.apple.quarantine /Applications/PaneAtlas.app
```

- `-d`는 속성을 지우고 `-r`은 앱 번들 안 파일 전체에 적용한다.
- 아래 명령의 출력에 `com.apple.quarantine`이 없으면 해제된 것이다.

```bash
xattr /Applications/PaneAtlas.app
```

터미널을 쓰지 않으려면 앱을 한 번 열어 경고가 뜬 뒤, 시스템 설정 → 개인정보 보호 및 보안 맨 아래의 「그래도 열기」를 누른다.

### 직접 빌드

직접 빌드하려면 macOS 27 이상, Xcode, [XcodeGen](https://github.com/yonaskolb/XcodeGen)이 필요하다.

```bash
xcodegen generate
xcodebuild -project PaneAtlas.xcodeproj -scheme PaneAtlas -configuration Debug -derivedDataPath build build
open build/Build/Products/Debug/PaneAtlas.app
```

### 처음 실행

처음 실행하면 아래 두 가지가 꺼져 있을 때 안내 창이 뜬다. 메뉴 막대에서도 상태를 볼 수 있다.

- **손쉬운 사용 권한**: 시스템 설정 → 개인정보 보호 및 보안 → 손쉬운 사용에서 PaneAtlas를 켠다. 창을 옮기는 데 필요하다.
- **「데스크탑 n으로 전환」 단축키**: 시스템 설정 → 키보드 → 키보드 단축키 → Mission Control에서 데스크탑 수만큼 켠다. 다른 데스크탑으로 옮길 때 쓴다.

## 지도

수식 키를 빠르게 두 번 누르면(기본 ⌘) 마우스가 있는 모니터에 지도가 열린다. 모든 모니터와 현재 데스크탑의 창이 실제 배치대로 그려지고, 모니터 아래에 데스크탑 타일이 있다. Esc를 누르거나 다른 곳을 클릭하면 닫힌다.

### 창 옮기기

창 상자를 끌어 모니터에 놓는다. 놓는 곳에 따라 자리가 정해지고, 끄는 동안 점선으로 미리 보인다.

```text
┌───┬──────────────────┬───┐
│ A │        T         │ B │
├───┤                  ├───┤
│   │                  │   │
│ L │        F         │ R │
│   │                  │   │
├───┤                  ├───┤
│ C │                  │ D │
└───┴──────────────────┴───┘
```

| 놓는 곳 | 자리 |
|---|---|
| A·B·C·D 모서리 | 그 모서리의 화면 1/4 |
| L·R 왼·오른쪽 띠 | 화면 1/2. ⇧ 누른 채 2/3, ⌥ 누른 채 1/3 |
| T 위쪽 띠 | 최대화 |
| F 안쪽 | 놓은 자리. 격자가 있으면 마우스 아래 칸 |

- 가장자리 띠는 지도에서 12pt 폭이다. 좌·우 띠의 위·아래 1/4 구간이 모서리다.
- 안쪽에 놓으면 놓은 자리에 두고, 창이 모니터보다 크면 모니터에 맞춘다. 설정에서 그 모니터에 격자를 정했으면 마우스 아래 칸에 맞춘다.
- 앱이 크기 변경을 거부해 목표와 다르게 놓이면 그 모니터에 2초 동안 표시가 뜬다.
- **⌘Z**: 지도에서 옮긴 것을 한 단계씩 되돌린다(앱이 켜져 있는 동안).

### 다른 데스크탑으로 옮기기

창 상자를 모니터 아래 데스크탑 타일에 놓으면 그 데스크탑으로 옮기고 전환한다. 전체 화면 타일에는 놓을 수 없다. 다른 데스크탑으로 옮긴 것은 ⌘Z로 되돌리지 않는다.

### 여러 창 함께 옮기기

⇧를 누른 채 창 상자를 클릭해 고르고 푼다(고른 상자는 체크 표시). 고른 창 하나를 끌어 다른 모니터에 놓으면 끈 창은 놓은 자리로, 나머지 고른 창은 원래 모니터 안 상대 위치를 유지한 채 그 모니터로 간다. ⌘Z 한 번에 함께 되돌아간다. ⇧ 없이 창 상자를 클릭하면 선택이 풀린다. 데스크탑 타일에 놓으면 끈 창만 옮긴다.

### 앱 창 모으기

지도 아래 앱 줄에서 앱 아이콘을 모니터로 끌어 놓으면 그 앱의 다른 모니터 창을 모두 그 모니터로 모은다. 모니터 안 상대 위치는 유지한다.

### 창 검색

`/`를 누르거나 머리줄 검색 칸에 입력하면 앱 이름·창 제목이 맞는 창이 강조된다. Enter를 누르면 가장 앞 창을 앞으로 가져오고 지도를 닫는다.

### 격자로 정리

모니터 사각형의 빈 곳을 우클릭해 「이 모니터의 창을 격자로 정리」를 고르면, 그 모니터의 창을 창 개수에 맞춘 격자(2개 2×1, 3~4개 2×2, 5~6개 3×2 …)에 지금 위치 순서대로 채운다. ⌘Z로 되돌린다. 어디서나 **⌃⌥T**를 누르면 마우스가 있는 모니터를 정리한다.

## 레이아웃

메뉴 막대 → 「레이아웃 저장…」으로 현재 창 배치를 이름을 붙여 저장하고, 「레이아웃 복원」으로 되돌린다. 저장한 모니터가 없으면 그 창은 건너뛴다.

설정 → 레이아웃에서 **자동 복원**을 켜면, 모니터를 꽂거나 빼서 구성이 저장할 때와 같아질 때 2초 뒤에 그 레이아웃을 적용한다. 해상도·배율만 바뀐 것은 해당하지 않는다.

## 앱별 배치 규칙

지도에서 창 상자를 우클릭해 「이 자리를 ○○ 규칙으로」를 고르면, 그 앱을 실행할 때마다 첫 창을 같은 모니터의 같은 자리에 둔다. 규칙은 설정 → 배치 규칙에서 지운다.

## 워크스페이스

워크스페이스는 이름 + 레이아웃 + 앱 목록이다. 설정 → 워크스페이스에서 만들고 레이아웃과 앱을 고른다. 메뉴 막대 → 「워크스페이스」에서 고르면 꺼져 있는 앱을 켜고, 창이 뜨길 기다린 뒤 레이아웃을 적용한다.

## 설정

메뉴 막대 → 「설정…」.

| 탭 | 내용 |
|---|---|
| 일반 | 지도를 여는 수식 키(⌘·⌥·⌃·⇧), 모니터별 격자(가로·세로 1~6, 1×1은 격자 없음) |
| 레이아웃 | 저장한 레이아웃, 자동 복원 켜기, 삭제 |
| 배치 규칙 | 앱별 배치 규칙 목록, 삭제 |
| 워크스페이스 | 추가, 레이아웃·앱 고르기, 삭제 |

## 자동화

바깥에서는 `paneatlas://` URL로 부른다. 터미널·AppleScript·단축어·Raycast 설정과 자동화 규칙 파일은 [docs/automation.md](docs/automation.md)에 있다.

| 동작 | URL | 터미널 |
|---|---|---|
| 지도 열기 | `paneatlas://open` | `paneatlas open` |
| 레이아웃 적용 | `paneatlas://layout/apply?name=desk-4` | `paneatlas layout apply desk-4` |
| 워크스페이스 전환 | `paneatlas://workspace/switch?name=coding` | `paneatlas workspace switch coding` |
| 격자로 정리 | `paneatlas://tile?display=current` | `paneatlas tile` |

터미널 명령은 `scripts/paneatlas`를 PATH에 링크해 쓴다.

```bash
ln -sf "$PWD/scripts/paneatlas" ~/.local/bin/paneatlas
```

자동화 규칙은 `~/Library/Application Support/PaneAtlas/automations.json`에 적는다. 앱 실행이나 모니터 구성 변경이 일어나면 정한 URL을 실행한다.

```json
[
  { "when": "appLaunch", "app": "com.apple.dt.Xcode", "run": "paneatlas://workspace/switch?name=coding" },
  { "when": "displaysChange", "displays": 3, "run": "paneatlas://layout/apply?name=desk-4" }
]
```

## 저장 위치

`~/Library/Application Support/PaneAtlas/`에 `layouts.json`(레이아웃), `rules.json`(배치 규칙), `workspaces.json`(워크스페이스), `automations.json`(자동화 규칙)을 둔다. 지도를 여는 키와 모니터별 격자는 UserDefaults에 둔다.

## 릴리즈

main의 커밋에 `v1.0.0` 형식 태그를 push하면 GitHub Actions(`.github/workflows/release.yml`)가 빌드해 Releases에 `PaneAtlas-v1.0.0.zip`과 릴리즈 노트를 올린다. 앱 버전은 태그에서 `v`를 뺀 값이다. 릴리즈 노트는 이전 `v` 태그 이후 커밋 제목을 기능·수정·기타로 나눈 것이다(`scripts/release-notes.sh`).

```bash
git tag v1.0.0 main
git push origin v1.0.0
```

## 알려진 문제

- 단축어 「URL 열기」로 `paneatlas://layout/apply`를 열면 레이아웃이 적용되지 않는다(#26). 터미널·AppleScript·Raycast는 동작한다.

## 라이선스

[MIT](LICENSE)
