#!/usr/bin/env bash
# 콘솔 에러 검사 훅 (Stop 훅)
#
# Claude가 작업을 끝내려 할 때, week4 앱이 GitHub 버전(origin/main)과 달라졌으면
# 화면 없는 크롬(headless)으로 앱을 "두 번" 열어 콘솔 에러를 찾아요.
#   1번째: 처음 설치한 폰처럼 빈 상태로 열기 (이때 날씨가 저장돼요)
#   2번째: 매일 쓰는 폰처럼 저장된 데이터가 있는 상태로 다시 열기
# 에러가 있으면 끝내지 못하게 막아요 (exit 2).

input=$(cat)
# 이미 한 번 막아서 Claude가 고치는 중이면 또 막지 않아요 (무한 반복 방지)
if printf '%s' "$input" | grep -q '"stop_hook_active"[[:space:]]*:[[:space:]]*true'; then
  exit 0
fi

cd "${CLAUDE_PROJECT_DIR:-$(dirname "$0")/../..}" || exit 0
git rev-parse --git-dir >/dev/null 2>&1 || exit 0
base=$(git rev-parse --verify -q origin/main >/dev/null && echo origin/main || echo HEAD)

# 앱 파일이 안 바뀌었으면 검사할 필요 없어요 (빨리 끝내기)
changed=$( { git diff --name-only "$base" -- week4 2>/dev/null; git ls-files --others --exclude-standard week4; } \
  | grep -v -E '^week4/(spec\.md|CLAUDE\.md)$')
[ -z "$changed" ] && exit 0

# 크롬이나 엣지 찾기 (없으면 검사를 건너뛰어요)
browser=""
for b in "/c/Program Files/Google/Chrome/Application/chrome.exe" \
         "/c/Program Files (x86)/Microsoft/Edge/Application/msedge.exe" \
         "/c/Program Files/Microsoft/Edge/Application/msedge.exe"; do
  [ -f "$b" ] && browser="$b" && break
done
if [ -z "$browser" ]; then
  echo "콘솔 검사 건너뜀: 크롬/엣지를 찾지 못했어요." >&2
  exit 0
fi

# 매번 새 임시 프로필 (내 진짜 크롬 데이터와 섞이지 않게)
profile=$(mktemp -d)
trap 'rm -rf "$profile"' EXIT
page="file:///$(cygpath -m "$PWD")/week4/index.html"

errors=""
for run in 1 2; do
  log=$("$browser" --headless --disable-gpu --no-first-run --user-data-dir="$(cygpath -m "$profile")" \
        --enable-logging=stderr --v=0 --virtual-time-budget=12000 --dump-dom "$page" 2>&1 >/dev/null)
  # 콘솔 줄 중에서 "Error"가 들어간 것만 골라요.
  # 아래 두 가지는 버그가 아니라서 빼요:
  #  - 파일로 직접 열면 서비스 워커/앱 정보를 못 읽는 것 (실제 사이트에선 정상)
  #  - 인터넷이 안 될 때 날씨를 못 받는 것 (앱이 DELAYED로 처리함)
  found=$(printf '%s\n' "$log" | grep 'CONSOLE' | grep -E 'Error|Uncaught|문제가 생겼어요' \
          | grep -v -E 'ServiceWorker|manifest|날씨를 받지 못했어요' \
          | sed -E 's/.*CONSOLE[^"]*"([^"]*)".*\(([0-9]+)\)$/  \1 (index.html \2번째 줄)/' \
          | awk '!seen[$0]++')   # 같은 에러가 여러 번 나오면 한 번만
  if [ -n "$found" ]; then
    label=$([ $run = 1 ] && echo "처음 열 때" || echo "저장된 데이터로 다시 열 때")
    errors+="[$label]"$'\n'"$found"$'\n'
  fi
done

if [ -n "$errors" ]; then
  {
    echo "⛔ 앱 콘솔에 에러가 있어요! 고친 뒤에 끝내세요."
    printf '%s' "$errors"
  } >&2
  exit 2
fi
exit 0
