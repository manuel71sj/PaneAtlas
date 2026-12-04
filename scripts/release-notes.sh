#!/bin/bash
# 이전 v태그부터 이 태그까지의 커밋 제목을 기능·수정·기타로 나눠 릴리즈 노트(마크다운)를 만든다.
#   scripts/release-notes.sh v1.0.0
set -euo pipefail

tag="$1"
previous=$(git describe --tags --abbrev=0 --match 'v*.*.*' "$tag^" 2>/dev/null || true)
subjects=$(git log --no-merges --format='%s' "${previous:+$previous..}$tag")

# 제목, grep 옵션(-E 맞는 것, -vE 맞지 않는 것), 패턴
section() {
  local lines
  lines=$(grep "$2" "$3" <<<"$subjects" || true)
  if [ -n "$lines" ]; then
    printf '## %s\n\n%s\n\n' "$1" "$(sed 's/^/- /' <<<"$lines")"
  fi
}

section "기능" -E '^feat'
section "수정" -E '^fix'
section "기타" -vE '^(feat|fix)'
