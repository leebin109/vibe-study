#!/usr/bin/env bash
# 7주차 첫 훅: CACHE_NAME 자동 체크 (Stop 훅)
#
# Claude가 작업을 끝내려고 할 때마다 실행돼요.
# week4 앱 파일이 GitHub에 올라간 버전(origin/main)과 달라졌는데
# sw.js의 CACHE_NAME은 그대로라면, 끝내지 못하게 막아요 (exit 2).
# 그래야 폰에 설치된 앱이 예전 복사본에 갇히지 않아요.

input=$(cat)

# 이미 한 번 막아서 Claude가 고치는 중이면 또 막지 않아요 (무한 반복 방지)
if printf '%s' "$input" | grep -q '"stop_hook_active"[[:space:]]*:[[:space:]]*true'; then
  exit 0
fi

cd "${CLAUDE_PROJECT_DIR:-$(dirname "$0")/../..}" || exit 0
git rev-parse --git-dir >/dev/null 2>&1 || exit 0

# 비교 기준: GitHub에 올라간 버전. 없으면 마지막 커밋.
base=$(git rev-parse --verify -q origin/main >/dev/null && echo origin/main || echo HEAD)

# 바뀐 앱 파일 (설명 문서 spec.md, CLAUDE.md는 앱이 아니라서 빼요)
changed=$( { git diff --name-only "$base" -- week4 2>/dev/null; git ls-files --others --exclude-standard week4; } \
  | grep -v -E '^week4/(spec\.md|CLAUDE\.md|tests\.html)$' | sort -u)
[ -z "$changed" ] && exit 0

old=$(git show "$base:week4/sw.js" 2>/dev/null | grep -o 'CACHE_NAME = "[^"]*"' | head -1)
new=$(grep -o 'CACHE_NAME = "[^"]*"' week4/sw.js 2>/dev/null | head -1)

if [ -n "$old" ] && [ "$old" = "$new" ]; then
  {
    echo "⛔ CACHE_NAME을 올리세요!"
    echo "week4 앱 파일이 바뀌었는데 week4/sw.js의 $new 는 GitHub 버전($base)과 같아요."
    echo "이대로 올리면 폰에 설치된 앱은 예전 복사본을 계속 보여줘요."
    echo "바뀐 파일:"
    printf '%s\n' "$changed" | sed 's/^/  - /'
    echo "해결: sw.js의 CACHE_NAME 숫자를 하나 올리세요 (예: v1 → v2)."
  } >&2
  exit 2
fi
exit 0
