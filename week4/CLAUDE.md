# week4: TODO TERMINAL

금융 터미널 느낌의 날짜별 할 일 앱. **기준 문서는 `spec.md`**: 기능을 바꾸면 스펙부터 고친다.
사용자가 iPhone 홈 화면에 설치해서 실제로 매일 쓰고 있다. 사용자 데이터를 잃게 만드는 변경은 특히 조심한다.

## 파일
- `index.html`: 앱 전체 (CSS, HTML, JavaScript)
- `manifest.webmanifest`, `icons/`: 홈 화면 설치용 앱 정보와 아이콘
- `sw.js`: 오프라인용 서비스 워커

## 절대 지킬 것
- localStorage 키 `todo-terminal-v1`과 할 일 모양 `{ id, text, cat, date: "YYYY-MM-DD", done }`을 **바꾸지 않는다**.
  바꿔야 하면 예전 데이터를 새 모양으로 옮기는 코드(마이그레이션)를 같이 만들고 사용자에게 먼저 설명한다.
- 사용자가 입력하거나 붙여넣은 글은 반드시 `escapeHTML()`을 거쳐 화면에 넣는다.
- 노션 비밀 키를 코드에 넣지 않는다. 공개 사이트라 누구나 볼 수 있다.

## 수정할 때 체크
- `sw.js`
  - 새 파일을 추가하면 `APP_FILES`에도 넣는다.
  - 앱 파일을 바꿔서 올릴 때는 `CACHE_NAME` 숫자를 올린다 (`v1` → `v2`). 그래야 폰의 예전 복사본이 바뀐다.
    `.claude/hooks/check-cache-name.sh` 훅이 잊으면 막는다 (vibe-study 폴더로 연 세션에서 동작).
- iPhone
  - 입력창 글자 크기는 16px 이상 (작으면 화면이 확대됨)
  - 위아래 여백은 `env(safe-area-inset-*)` 유지
  - 한글 입력 중 Enter는 `e.isComposing`으로 무시
  - 위치 권한 창은 답이 안 올 수 있다 (홈 화면 앱). 위치, 인터넷 요청은 항상 시간 제한(`withTimeout`, `AbortController`)을 둔다
- 카테고리는 공부(STUDY), 운동(GYM), 생활(LIFE) 3개. `CATS` 객체 한 곳에서 관리한다.

## 디자인
- 검은 배경, 고정폭 글꼴, 색은 `:root`의 CSS 변수만 쓴다 (초록 = 상승/완료, 빨강 = 하락, 주황 = 강조).
- 금융 용어로 표현한다: 달성률 = INDEX, 완료 = FILLED, 전부 완료 = MARKET CLOSED.
- 실제 금융 회사의 로고나 이름은 쓰지 않는다.

## 날씨 (7주차, spec.md 10번)
- Open-Meteo 날씨·대기질 API. 키가 필요 없어서 브라우저에서 바로 부른다.
- 날씨는 별도 키 `todo-terminal-weather`에 저장한다. 할 일 데이터와 섞지 않는다.
- 위치 좌표는 소수 둘째 자리로 줄여서 보낸다. 실패하면 서울.
- 기준값은 맨 위 상수 한 곳: `RAIN_ALERT`(70), `WX_REFRESH_MS`(30분). 미세먼지 등급은 `pmGrade()`.
- 날씨는 부가 기능이다. `render()`에서 부르는 날씨 함수는 `safely()`로 감싸서, 날씨가 망가져도 할 일은 동작하게 한다.
- `render()`가 쓰는 도우미는 `function`으로 만든다. 처음 `render()` 호출보다 아래에 있는 `const`/`let`은 아직 준비 전이라 앱이 멈춘다.

## 동기화 (8주차, spec.md 11번)
- Supabase(DB + 로그인)를 외부 라이브러리 없이 `fetch`로 부른다. 표 구조와 규칙은 `supabase/schema.sql`.
- 코드에는 **공개 키(publishable)만** 넣는다. 비밀 키(secret/service_role)는 절대 넣지 않는다.
- 동기화 정보(로그인 표, 바꾼 시각, 지운 목록)는 별도 키 `todo-terminal-sync`에 둔다. 할 일 모양은 그대로.
- 할 일을 바꾸는 코드는 꼭 `saveTasks()`를 거친다. 거기서 바뀐 것을 찾아 서버에 올린다 (`noteLocalChanges`).
- 새 표를 만들면 RLS 규칙("내 것만")을 같이 만들고, 다른 계정으로 안 보이는지 테스트한다.
- 비밀번호는 Claude가 입력하지 않는다. 진짜 서버 테스트의 가입·로그인은 사용자가 직접 한다.

## 노션 가져오기
- 이번엔 **붙여넣기 방식**이다. 노션 API 자동 연동은 서버를 배우는 주차에 키를 서버에 숨겨서 만든다.
- 붙여넣기 형식과 인식 규칙은 `spec.md` 7번. 해석은 `parsePlan()`이 한다.
- 새 형식을 지원할 때는 예전 형식(날짜 4종, `- [ ]`/`- [x]`, 카테고리 구역, 중복 제외)이 계속 되는지 다시 테스트한다.
