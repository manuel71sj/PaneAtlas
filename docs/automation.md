# PaneAtlas 자동화

PaneAtlas는 `paneatlas://` URL로 부를 수 있다. 터미널·AppleScript·단축어·Raycast는 모두 이 URL을 연다.

| 동작 | URL | 터미널 |
|---|---|---|
| 지도 열기 | `paneatlas://open` | `paneatlas open` |
| 레이아웃 적용 | `paneatlas://layout/apply?name=desk-4` | `paneatlas layout apply desk-4` |
| 워크스페이스 전환 | `paneatlas://workspace/switch?name=coding` | `paneatlas workspace switch coding` |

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
