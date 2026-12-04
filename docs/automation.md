# PaneAtlas 자동화

PaneAtlas는 `paneatlas://` URL로 부를 수 있다. 터미널·AppleScript·단축어·Raycast는 모두 이 URL을 연다.

| 동작 | URL | 터미널 |
|---|---|---|
| 지도 열기 | `paneatlas://open` | `paneatlas open` |
| 레이아웃 적용 | `paneatlas://layout/apply?name=desk-4` | `paneatlas layout apply desk-4` |
| 워크스페이스 전환 | `paneatlas://workspace/switch?name=coding` | `paneatlas workspace switch coding` |
| 마우스가 있는 모니터의 창을 격자로 정리 | `paneatlas://tile?display=current` | `paneatlas tile` |

격자 정리는 단축키 ⌃⌥T와 지도의 모니터 우클릭 메뉴 「이 모니터의 창을 격자로 정리」로도 부른다. 지도에서 정리한 것은 ⌘Z로 되돌린다.

이름에 공백이나 한글이 있으면 터미널 명령은 따옴표로 감싼다(`paneatlas layout apply "책상 4대"`). 스크립트가 URL 인코딩을 한다.

## 터미널

저장소의 `scripts/paneatlas`를 PATH에 있는 폴더에 링크한다.

```bash
ln -sf "$PWD/scripts/paneatlas" ~/.local/bin/paneatlas
```

## AppleScript

```applescript
open location "paneatlas://layout/apply?name=desk-4"
```

## 단축어

「URL」 동작에 `paneatlas://workspace/switch?name=coding`을 넣고 「URL 열기」로 연다.

## Raycast

Raycast 설정 → Extensions → Script Commands → Add Directories에서 저장소의 `scripts` 폴더를 추가한다. 「PaneAtlas」 명령에 터미널과 같은 인자(예: `layout`, `apply`, `desk-4`)를 넣는다.

## 자동화 규칙

`~/Library/Application Support/PaneAtlas/automations.json`에 트리거 → 동작을 적는다. 동작은 위 표의 URL이다. 파일은 트리거가 일어날 때마다 읽으므로 고친 뒤 앱을 다시 켜지 않아도 된다.

```json
[
  { "when": "appLaunch", "app": "com.apple.dt.Xcode", "run": "paneatlas://workspace/switch?name=coding" },
  { "when": "displaysChange", "displays": 3, "run": "paneatlas://layout/apply?name=desk-4" },
  { "when": "displaysChange", "displays": 1, "run": "paneatlas://layout/apply?name=laptop" }
]
```

- `appLaunch`: `app`(번들 ID)이 실행되면 그 앱의 첫 창이 뜬 뒤(최대 5초) 실행한다.
- `displaysChange`: 모니터를 꽂거나 빼서 조합이 바뀌면 2초 뒤에 실행한다. 해상도·배율만 바뀐 것은 트리거가 아니다. `displays`를 적으면 바뀐 뒤 모니터가 그 개수일 때만 실행한다.
