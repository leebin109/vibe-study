// TODO TERMINAL 9주차: 노션 계획 페이지 → 붙여넣기 모양 글 (Supabase 서버 함수)
//
// 이 파일은 기록용이에요. Supabase 대시보드 → Edge Functions → 새 함수(이름: notion-plan)
// 편집기에 이 내용을 통째로 붙여넣고 Deploy 하세요.
//
// 비밀 설정(Edge Functions → Secrets)에 두 개가 있어야 해요 (코드에는 절대 안 적어요!):
//   NOTION_TOKEN   : 노션 연결(Integration)의 비밀 키
//   NOTION_PAGE_ID : 계획 페이지 주소 (주소 전체를 넣어도 돼요. 끝의 32글자만 골라 써요)
//
// 하는 일:
//   1) 로그인한 사람인지 확인 (아니면 거절)
//   2) 노션 API로 페이지의 블록(줄)을 끝까지 읽기
//   3) 앱의 붙여넣기 칸과 같은 모양의 글로 바꿔서 돌려주기
//      제목/문단 → 그대로, 체크박스 → "- [ ] 할 일" / "- [x] 한 일", 목록 → "- 내용"

const NOTION_VERSION = "2022-06-28";
const MAX_CHILD_READS = 40;          // 토글 안쪽 읽기 횟수 제한 (너무 큰 페이지 방지)

// 브라우저(다른 주소의 앱)에서 부를 수 있게 허락하는 머리말 (CORS)
const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function reply(status, body) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS, "Content-Type": "application/json; charset=utf-8" },
  });
}

// ----- 노션 블록 → 글 한 줄 (앱의 parsePlan이 읽는 모양) -----
// 서버 밖에서도 테스트할 수 있게 노션을 부르지 않는 순수한 함수로 만들었어요.
function plainText(richText) {
  return (richText || []).map((t) => t.plain_text || "").join("").trim();
}

function blockToLine(block) {
  const type = block.type;
  const data = block[type] || {};
  const text = plainText(data.rich_text);
  switch (type) {
    case "heading_1":
    case "heading_2":
    case "heading_3":
    case "paragraph":
    case "toggle":               // 토글 제목은 날짜("12월 13일")일 때가 많아서 그대로 둬요
      return text;
    case "to_do":
      return text ? (data.checked ? "- [x] " : "- [ ] ") + text : "";
    case "bulleted_list_item":
    case "numbered_list_item":
      return text ? "- " + text : "";
    default:
      return "";                 // 그림, 구분선, 표 등은 건너뛰어요
  }
}

// blocks: [{ block, children: [block...] }] → 글
function blocksToText(items) {
  const lines = [];
  for (const { block, children } of items) {
    const line = blockToLine(block);
    if (line) lines.push(line);
    for (const child of children || []) {
      const childLine = blockToLine(child);
      if (childLine) lines.push(childLine);
    }
  }
  return lines.join("\n");
}

// ----- 캘린더 표(데이터베이스) → 글 -----
// 한 행 = 하루: { date: "2027-03-16", title: "03/16 (화) · 선형대수", done: false, blocks: [본문 블록...] }
// 본문의 체크박스 중 "선택" 제목 아래 것은 빼고(필수만), 체크박스가 없는 날은 행 제목을 할 일 하나로.
function calendarToText(rows) {
  const lines = [];
  for (const row of rows) {
    if (!row.date) continue;
    const todos = [];
    let optional = false;                       // 지금 "선택" 구역 안인지
    for (const block of row.blocks || []) {
      if (/^heading_[123]$/.test(block.type)) {
        optional = plainText(block[block.type].rich_text).includes("선택");
        continue;
      }
      if (block.type === "to_do" && !optional) {
        const line = blockToLine(block);
        if (line) todos.push(line);
      }
    }
    if (!todos.length && row.title) {
      // "03/14 (일) · 주간 점검" → "주간 점검" (앞의 날짜는 날짜 줄과 겹치니까 떼요)
      const name = row.title.replace(/^\s*\d{1,2}\/\d{1,2}\s*(\([^)]*\))?\s*[·:\-]?\s*/, "").trim() || row.title;
      todos.push((row.done ? "- [x] " : "- [ ] ") + name);
    }
    lines.push(row.date, "공부", ...todos);     // "공부" 줄 = 아래 할 일은 공부 카테고리 (붙여넣기 규칙)
  }
  return lines.join("\n");
}

// 오늘 날짜(한국 시간) + n일 → "YYYY-MM-DD"
function seoulDate(addDays) {
  const d = new Date(Date.now() + 9 * 3600e3 + addDays * 86400e3);
  return d.toISOString().slice(0, 10);
}

// ----- 노션 API 부르기 -----
async function notionGet(path, token) {
  const res = await fetch(`https://api.notion.com/v1/${path}`, {
    headers: { Authorization: `Bearer ${token}`, "Notion-Version": NOTION_VERSION },
  });
  return { ok: res.ok, status: res.status, data: await res.json() };
}

// 어느 페이지를 읽었는지 알려 주려고 제목을 가져와요. 데이터베이스(표) 주소면 그것도 알려줘요.
async function pageInfo(pageId, token) {
  const page = await notionGet(`pages/${pageId}`, token);
  if (page.ok) {
    const props = page.data.properties || {};
    const titleProp = Object.values(props).find((p) => p && p.type === "title");
    return { kind: "page", title: titleProp ? plainText(titleProp.title) : "" };
  }
  const db = await notionGet(`databases/${pageId}`, token);
  if (db.ok) return { kind: "database", title: plainText(db.data.title), properties: db.data.properties || {} };
  return { kind: "unknown", title: "", status: page.status, code: page.data.code };
}

// 캘린더 표에서 "오늘 이후 일정이 있는 날" DAYS개를 찾고, 각 행의 본문을 읽어요
// (비어 있는 날짜는 건너뛰어요. 예: 캘린더가 12/22부터 시작하면 오늘이 12/11이어도 12/22~12/28)
const DAYS = 7;
async function readCalendar(dbId, properties, token) {
  const props = Object.entries(properties);
  const dateProp = (props.find(([, p]) => p.type === "date") || [])[0];
  const doneProp = (props.find(([, p]) => p.type === "checkbox") || [])[0];
  if (!dateProp) {
    const e = new Error("no date column");
    e.code = "no_date_column";
    throw e;
  }
  const res = await fetch(`https://api.notion.com/v1/databases/${dbId}/query`, {
    method: "POST",
    headers: { Authorization: `Bearer ${token}`, "Notion-Version": NOTION_VERSION, "Content-Type": "application/json" },
    body: JSON.stringify({
      filter: { property: dateProp, date: { on_or_after: seoulDate(0) } },   // 오늘(한국 시간) 이후
      sorts: [{ property: dateProp, direction: "ascending" }],               // 가까운 날부터
      page_size: DAYS,                                                       // 7개만
    }),
  });
  const data = await res.json();
  if (!res.ok) {
    const e = new Error(data.message || "query " + res.status);
    e.status = res.status;
    e.code = data.code;
    throw e;
  }
  const rows = [];
  for (const page of data.results) {             // 하루씩 본문 읽기 (최대 7번)
    const p = page.properties || {};
    const titleProp = Object.values(p).find((x) => x && x.type === "title");
    rows.push({
      date: (p[dateProp] && p[dateProp].date && p[dateProp].date.start || "").slice(0, 10),
      title: titleProp ? plainText(titleProp.title) : "",
      done: !!(doneProp && p[doneProp] && p[doneProp].checkbox),
      blocks: await notionChildren(page.id, token),
    });
  }
  return rows;
}

async function notionChildren(blockId, token) {
  const all = [];
  let cursor = undefined;
  do {                                        // 노션은 100개씩 나눠 줘요 → 끝까지 이어서 받기
    const url = new URL(`https://api.notion.com/v1/blocks/${blockId}/children`);
    url.searchParams.set("page_size", "100");
    if (cursor) url.searchParams.set("start_cursor", cursor);
    const res = await fetch(url, {
      headers: { Authorization: `Bearer ${token}`, "Notion-Version": NOTION_VERSION },
    });
    const data = await res.json();
    if (!res.ok) {
      const err = new Error(data.message || "notion " + res.status);
      err.status = res.status;
      err.code = data.code;
      throw err;
    }
    all.push(...data.results);
    cursor = data.has_more ? data.next_cursor : undefined;
  } while (cursor);
  return all;
}

function pageIdFrom(value) {
  // 주소 전체, 하이픈 있는 ID, 32글자 ID 모두 받아요.
  const raw = String(value || "").trim();
  // 옆으로 열린 창(사이드 보기)에서 복사한 주소는 "부모페이지?p=진짜페이지ID" 모양이에요 → p= 를 먼저 봐요
  const peek = raw.match(/[?&]p=([0-9a-f]{32})/i);
  if (peek) return peek[1].toLowerCase();
  // 보통 주소는 "제목-ID" 모양이라, ?뒤를 떼고 하이픈을 지운 뒤 **맨 끝 32글자**가 ID예요.
  // (제목이 cafe처럼 a~f 글자로 끝나도 헷갈리지 않게 끝에서부터 잘라요)
  const clean = raw.split(/[?#]/)[0].replace(/-/g, "");
  const m = clean.match(/[0-9a-f]{32}$/i);
  return m ? m[0].toLowerCase() : "";
}

// ----- 서버 함수 본체 -----
Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });

  // 1) 로그인한 사람인지 Supabase에 물어보기
  const auth = req.headers.get("Authorization") || "";
  const userRes = await fetch(`${Deno.env.get("SUPABASE_URL")}/auth/v1/user`, {
    headers: { Authorization: auth, apikey: Deno.env.get("SUPABASE_ANON_KEY") || "" },
  });
  if (!auth.startsWith("Bearer ") || !userRes.ok) {
    return reply(401, { code: "not_logged_in", error: "로그인한 사람만 쓸 수 있어요." });
  }

  // 1-2) 주인만 허용 (15번). Secrets에 OWNER_EMAIL을 넣어 두면 그 계정만 노션을 읽을 수 있어요.
  //      넣지 않았으면 예전처럼 로그인한 사람 모두 허용 (지금은 가입이 막혀 있어서 주인뿐)
  const owner = (Deno.env.get("OWNER_EMAIL") || "").trim().toLowerCase();
  if (owner) {
    const user = await userRes.json().catch(() => ({}));
    if (String(user.email || "").toLowerCase() !== owner) {
      return reply(403, { code: "not_owner", error: "이 노션 계획은 주인 계정만 불러올 수 있어요." });
    }
  }

  // 2) 비밀 설정 확인
  const token = Deno.env.get("NOTION_TOKEN");
  const pageId = pageIdFrom(Deno.env.get("NOTION_PAGE_ID"));
  if (!token || !pageId) {
    return reply(500, { code: "no_secrets", error: "Supabase Secrets에 NOTION_TOKEN, NOTION_PAGE_ID가 필요해요." });
  }

  // 3) 노션 페이지 읽기 (토글처럼 안쪽이 있는 블록은 한 단계까지)
  try {
    const info = await pageInfo(pageId, token);
    if (info.kind === "database") {
      // 캘린더 표: 오늘부터 7일 행의 필수 체크박스
      const rows = await readCalendar(pageId, info.properties, token);
      return reply(200, { text: calendarToText(rows), blocks: rows.length, title: info.title, kind: "calendar", days: DAYS });
    }
    if (info.kind === "unknown") {
      const e = new Error(info.code || "page");
      e.status = info.status;
      e.code = info.code;
      throw e;
    }
    const top = await notionChildren(pageId, token);
    let reads = 0;
    const items = [];
    for (const block of top) {
      let children = [];
      if (block.has_children && block.type !== "child_page" && reads < MAX_CHILD_READS) {
        reads++;
        children = await notionChildren(block.id, token);
      }
      items.push({ block, children });
    }
    return reply(200, { text: blocksToText(items), blocks: top.length, title: info.title });
  } catch (e) {
    if (e.status === 401) return reply(502, { code: "bad_token", error: "노션 비밀 키가 맞지 않아요." });
    if (e.status === 404 || e.code === "object_not_found") {
      return reply(502, { code: "not_shared", error: "노션 페이지를 찾을 수 없어요. 페이지의 연결(Connections)에 이 연결을 추가했는지, 페이지 주소가 맞는지 확인하세요." });
    }
    if (e.status === 429) return reply(502, { code: "rate_limited", error: "노션이 잠깐 바빠요. 조금 뒤에 다시 해 주세요." });
    if (e.code === "no_date_column") return reply(502, { code: "no_date_column", error: "이 표에는 날짜 칸이 없어요. 날짜 칸이 있는 캘린더 표나 일반 페이지 주소를 넣어 주세요." });
    return reply(502, { code: "notion_error", error: "노션에서 읽지 못했어요: " + e.message });
  }
});
