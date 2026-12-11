#!/usr/bin/env bash
# 자동 테스트 훅 (Stop 훅, spec.md 13번)
#
# Claude가 작업을 끝내려 할 때, week4 앱이 GitHub 버전(origin/main)과 달라졌으면
# 화면 없는 크롬으로 week4/tests.html을 열어 자동 테스트를 전부 돌려요.
# 하나라도 실패하면 끝내지 못하게 막아요 (exit 2).
#
# 직접 돌리기:  echo '{}' | bash .claude/hooks/run-tests.sh --always

input=$(cat)
# 이미 한 번 막아서 Claude가 고치는 중이면 또 막지 않아요 (무한 반복 방지)
if printf '%s' "$input" | grep -q '"stop_hook_active"[[:space:]]*:[[:space:]]*true'; then
  exit 0
fi

cd "${CLAUDE_PROJECT_DIR:-$(dirname "$0")/../..}" || exit 0

# --always 없이 부르면(훅) 앱 파일이 바뀌었을 때만 돌려요
if [ "$1" != "--always" ] && git rev-parse --git-dir >/dev/null 2>&1; then
  base=$(git rev-parse --verify -q origin/main >/dev/null && echo origin/main || echo HEAD)
  changed=$( { git diff --name-only "$base" -- week4 2>/dev/null; git ls-files --others --exclude-standard week4; } \
    | grep -v -E '^week4/(spec\.md|CLAUDE\.md)$')
  [ -z "$changed" ] && exit 0
fi

# 크롬이나 엣지 찾기 (없으면 건너뛰어요)
browser=""
for b in "/c/Program Files/Google/Chrome/Application/chrome.exe" \
         "/c/Program Files (x86)/Microsoft/Edge/Application/msedge.exe" \
         "/c/Program Files/Microsoft/Edge/Application/msedge.exe"; do
  [ -f "$b" ] && browser="$b" && break
done
if [ -z "$browser" ]; then
  echo "자동 테스트 건너뜀: 크롬/엣지를 찾지 못했어요." >&2
  exit 0
fi

# 매번 새 임시 프로필 (내 진짜 크롬 데이터와 섞이지 않게)
profile=$(mktemp -d)
trap 'rm -rf "$profile"' EXIT
page="file:///$(cygpath -m "$PWD")/week4/tests.html"

# --allow-file-access-from-files: 파일로 연 테스트 페이지가 안쪽 창의 앱을 들여다볼 수 있게
# --virtual-time-budget: 기다리는 시간(1.5초 등)을 빨리 감기해서 금방 끝나요
dom=$("$browser" --headless --disable-gpu --no-first-run --allow-file-access-from-files \
      --user-data-dir="$(cygpath -m "$profile")" --virtual-time-budget=120000 --dump-dom "$page" 2>/dev/null)

# 결과 칸(<pre id="summary">)만 꺼내요
summary=$(printf '%s' "$dom" | tr '\n' '\f' | sed -E 's/.*<pre id="summary"[^>]*>([^<]*)<\/pre>.*/\1/' | tr '\f' '\n' \
  | sed -e 's/&lt;/</g' -e 's/&gt;/>/g' -e 's/&quot;/"/g' -e "s/&#39;/'/g" -e 's/&amp;/\&/g')

case "$summary" in
  "RESULT: PASS"*)
    [ "$1" = "--always" ] && echo "$summary"
    exit 0 ;;
  "RESULT: FAIL"*)
    { echo "⛔ 자동 테스트가 실패했어요! 고친 뒤에 끝내세요."; echo "$summary"; } >&2
    exit 2 ;;
  *)
    { echo "⛔ 자동 테스트가 끝나지 않았어요 (결과를 못 읽음)."; printf '%s\n' "$summary" | head -5; } >&2
    exit 2 ;;
esac
