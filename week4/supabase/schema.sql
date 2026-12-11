-- TODO TERMINAL 8주차: 할 일 표 + "내 할 일은 나만" 규칙
-- Supabase 대시보드 → SQL Editor → 새 쿼리에 이 파일 전체를 붙여넣고 Run을 누르세요.
-- 여러 번 실행해도 괜찮게 만들었어요.

-- 1) 할 일 표
--    앱의 할 일 모양 { id, text, cat, date, done } + 주인(user_id), 바꾼 시각, 지웠는지
create table if not exists public.tasks (
  user_id    uuid        not null default auth.uid() references auth.users (id) on delete cascade,
  id         text        not null,
  text       text        not null check (char_length(text) between 1 and 500),
  cat        text        not null check (cat in ('study', 'gym', 'life')),
  date       date        not null,
  done       boolean     not null default false,
  deleted    boolean     not null default false,   -- 지운 할 일도 "지웠음" 표시로 남겨서 다른 기기에 알려요
  updated_at timestamptz not null default now(),   -- 나중에 바꾼 쪽이 이기는 기준
  primary key (user_id, id)
);

-- 2) RLS(행 단위 보안) 켜기: 이게 켜져 있으면 규칙에 맞는 줄만 보이고 바꿀 수 있어요
alter table public.tasks enable row level security;

-- 3) 규칙: 로그인한 사람은 "user_id가 자기인 줄"만 보고, 넣고, 고칠 수 있어요
--    (지우기는 실제로 지우지 않고 deleted = true로 고치는 방식이라 delete 규칙은 없어요)
drop policy if exists "내 할 일 보기" on public.tasks;
drop policy if exists "내 할 일 넣기" on public.tasks;
drop policy if exists "내 할 일 고치기" on public.tasks;

create policy "내 할 일 보기" on public.tasks
  for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "내 할 일 넣기" on public.tasks
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

create policy "내 할 일 고치기" on public.tasks
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- 4) 로그인한 사람만 이 표를 쓸 수 있게 (로그인 안 한 사람은 아예 못 봐요)
revoke all on public.tasks from anon;
grant select, insert, update on public.tasks to authenticated;
-- Supabase는 기본으로 지우기 권한도 주기 때문에 따로 빼요.
-- (빼지 않아도 delete 규칙이 없어서 RLS가 0개만 지우게 막지만, 아예 "권한 없음"이 더 확실해요)
revoke delete, truncate on public.tasks from authenticated;
