#!/usr/bin/env bash
# 배포 스킬의 도우미: GitHub Pages에 새 버전이 올라올 때까지 기다려요.
#
# 사용법: bash .claude/skills/deploy/wait-live.sh <파일 경로> <찾을 글자>
#   예)   bash .claude/skills/deploy/wait-live.sh week4/sw.js 'todo-terminal-v8'
#
# 10초마다 배포 사이트의 그 파일을 받아서, 찾는 글자가 들어 있으면 "반영됨"이에요.
# 최대 2분(12번) 기다려요. 반영되면 exit 0, 아니면 exit 1.

file="$1"
want="$2"
if [ -z "$file" ] || [ -z "$want" ]; then
  echo "사용법: wait-live.sh <파일 경로> <찾을 글자>" >&2
  exit 2
fi

url="https://leebin109.github.io/vibe-study/$file"
for i in $(seq 1 12); do
  # ?t=숫자 를 붙여서 예전 복사본(캐시) 말고 새로 받아요
  if curl -s -m 10 "$url?t=$RANDOM$i" | grep -qF -- "$want"; then
    echo "반영됨: $((i * 10 - 10))~$((i * 10))초 ($url)"
    exit 0
  fi
  [ "$i" -lt 12 ] && sleep 10
done
echo "아직 반영 안 됨 (2분 기다림): $url" >&2
exit 1
