---
name: deploy
description: vibe-study의 바뀐 파일을 커밋하고 GitHub에 푸시한 뒤, GitHub Pages 배포 사이트에 반영됐는지 확인하고 한국어 표로 보고한다. 사용자가 "커밋하고 푸시해줘", "올려줘", "배포해줘", /deploy 처럼 직접 요청할 때만 쓴다. 사용자가 요청하지 않았으면 쓰지 않는다.
---

# 배포 (커밋 → 푸시 → 배포 확인)

사용자는 코딩 초보다. 모든 안내와 보고는 쉬운 한국어로 한다.

## 1. 올릴 것 확인
- `git status --short`로 바뀐 파일을 본다. 바뀐 게 없으면 "올릴 변경이 없어요"라고 말하고 끝낸다.
- 아래 파일은 올리지 않는다. 있으면 사용자에게 알린다.
  - `.claude/settings.local.json`, `.env` 같은 개인 설정
  - 테스트용 임시 파일 (예: `week4/convert-test.js`)
- 비밀 키 검사: 바뀐 파일에서 `ntn_`, `secret_`, `service_role`, `sb_secret_`를 찾는다.
  찾은 줄을 직접 읽고, **진짜 키 값**(예: `ntn_` 뒤에 긴 글자)이면 **멈추고** 사용자에게 알린다.
  규칙 설명이나 변수 이름처럼 키 값이 없는 줄이면 괜찮다. (Supabase 공개 키 `sb_publishable_`도 괜찮다)

## 2. 올리기 전 검사
- `week4/`의 앱 파일이 바뀌었으면 훅 세 개를 직접 돌려서 모두 통과하는지 본다.
  ```bash
  export CLAUDE_PROJECT_DIR="$PWD"
  for h in check-cache-name check-console run-tests; do echo '{}' | bash .claude/hooks/$h.sh; echo "$h=$?"; done
  ```
- 하나라도 0이 아니면 커밋하지 않고, 무엇이 실패했는지 알려준다.

## 3. 커밋하고 푸시 (터미널 탭에서)
- Claude의 셸에서는 GitHub 로그인이 안 보인다. **터미널 탭**(`run_in_terminal`)에서 실행한다.
  - 열려 있는 터미널 탭이 있으면 그 탭을 다시 쓴다.
  - 명령은 한 줄, 영어(ASCII)만 쓴다. 메시지에 "using"이라는 단어는 쓰지 않는다 (막힘).
- 파일은 이름을 하나씩 적어서 `git add` 한다 (`git add -A` 쓰지 않기).
- 커밋 메시지
  - 영어 한 줄 요약 + 필요하면 설명 한 단락 (`-m` 여러 개)
  - 마지막 `-m`은 시스템이 알려 준 Co-Authored-By 줄
- 한 줄 예:
  `git add week4/index.html week4/sw.js; git commit -m "Short summary" -m "Why it changed." -m "Co-Authored-By: ..."; git push`
- `read_terminal`로 결과를 읽고 `main -> main`이 나왔는지 확인한다. 실패하면 에러를 그대로 보여 주고 멈춘다.

## 4. 배포 확인
- 푸시 후 1분쯤 지나면 GitHub Pages(https://leebin109.github.io/vibe-study/)에 반영된다.
- 이 스킬 폴더의 `wait-live.sh`로 기다린다. 이번에 바뀐 파일과, 그 파일에 새로 생긴 글자 하나를 고른다.
  ```bash
  bash .claude/skills/deploy/wait-live.sh week4/sw.js 'todo-terminal-v8'
  ```
  - week4 앱을 바꿨으면 `week4/sw.js`의 새 `CACHE_NAME`으로 확인한다
  - `.claude/`처럼 점(.)으로 시작하는 폴더와 문서(spec.md 등)만 바꿨으면 사이트에는 안 보인다 (Pages가 점 폴더를 안 올림).
    대신 GitHub 저장소에 올라갔는지 확인한다:
    `curl -s "https://raw.githubusercontent.com/leebin109/vibe-study/main/<파일 경로>" | head -3`
- 2분이 지나도 안 바뀌면 "아직 반영 중이에요. 조금 뒤에 다시 확인할게요"라고 말한다.

## 5. 보고 (한국어)
- 커밋 번호와 바뀐 파일 목록을 코드 블록으로 보여 준다 (파일마다 한 줄 설명).
- 배포 확인 결과를 표로 보여 준다 (반영까지 걸린 시간 포함).
- week4 앱이 바뀌었으면 마지막에 덧붙인다: "폰에서는 홈 화면 앱을 완전히 닫았다가 한두 번 다시 열면 새 버전이 보여요"
