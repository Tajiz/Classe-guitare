-- ============================================================
-- CARNET DE TRAVAIL + ANNONCES PAR ELEVE
-- A exécuter UNE FOIS dans Supabase > SQL Editor (après supabase-annonces.sql).
-- ============================================================
begin;

create table if not exists public.homework (
  id uuid primary key default gen_random_uuid(),
  teacher_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  title text not null,
  body text not null default '',
  due_date date,
  target_all boolean not null default false,
  created_at timestamptz not null default now()
);

do $$
declare ts text; td text;
begin
  select format_type(atttypid, atttypmod) into ts from pg_attribute where attrelid = 'public.students'::regclass and attname = 'id';
  select format_type(atttypid, atttypmod) into td from pg_attribute where attrelid = 'public.days'::regclass and attname = 'id';
  execute format('create table if not exists public.announcement_students (announcement_id uuid not null references public.announcements(id) on delete cascade, student_id %s not null references public.students(id) on delete cascade, primary key (announcement_id, student_id))', ts);
  execute format('create table if not exists public.homework_days (homework_id uuid not null references public.homework(id) on delete cascade, day_id %s not null references public.days(id) on delete cascade, primary key (homework_id, day_id))', td);
  execute format('create table if not exists public.homework_students (homework_id uuid not null references public.homework(id) on delete cascade, student_id %s not null references public.students(id) on delete cascade, primary key (homework_id, student_id))', ts);
  execute format('create table if not exists public.homework_done (homework_id uuid not null references public.homework(id) on delete cascade, student_id %s not null references public.students(id) on delete cascade, done_at timestamptz not null default now(), primary key (homework_id, student_id))', ts);
end $$;

alter table public.announcement_students enable row level security;
alter table public.homework enable row level security;
alter table public.homework_days enable row level security;
alter table public.homework_students enable row level security;
alter table public.homework_done enable row level security;

drop policy if exists "ans_select" on public.announcement_students;
create policy "ans_select" on public.announcement_students for select to authenticated using (exists (select 1 from public.announcements a where a.id = announcement_id and a.teacher_id = auth.uid()));
drop policy if exists "ans_insert" on public.announcement_students;
create policy "ans_insert" on public.announcement_students for insert to authenticated with check (exists (select 1 from public.announcements a where a.id = announcement_id and a.teacher_id = auth.uid()) and exists (select 1 from public.students s join public.days d on d.id = s.day_id where s.id = student_id and d.teacher_id = auth.uid()));
drop policy if exists "ans_delete" on public.announcement_students;
create policy "ans_delete" on public.announcement_students for delete to authenticated using (exists (select 1 from public.announcements a where a.id = announcement_id and a.teacher_id = auth.uid()));
drop policy if exists "hw_select" on public.homework;
create policy "hw_select" on public.homework for select to authenticated using (teacher_id = auth.uid());
drop policy if exists "hw_update" on public.homework;
create policy "hw_update" on public.homework for update to authenticated using (teacher_id = auth.uid());
drop policy if exists "hw_delete" on public.homework;
create policy "hw_delete" on public.homework for delete to authenticated using (teacher_id = auth.uid());
drop policy if exists "hw_insert" on public.homework;
create policy "hw_insert" on public.homework for insert to authenticated with check (teacher_id = auth.uid());
drop policy if exists "hwd_select" on public.homework_days;
create policy "hwd_select" on public.homework_days for select to authenticated using (exists (select 1 from public.homework h where h.id = homework_id and h.teacher_id = auth.uid()));
drop policy if exists "hwd_insert" on public.homework_days;
create policy "hwd_insert" on public.homework_days for insert to authenticated with check (exists (select 1 from public.homework h where h.id = homework_id and h.teacher_id = auth.uid()) and exists (select 1 from public.days d where d.id = day_id and d.teacher_id = auth.uid()));
drop policy if exists "hwd_delete" on public.homework_days;
create policy "hwd_delete" on public.homework_days for delete to authenticated using (exists (select 1 from public.homework h where h.id = homework_id and h.teacher_id = auth.uid()));
drop policy if exists "hws_select" on public.homework_students;
create policy "hws_select" on public.homework_students for select to authenticated using (exists (select 1 from public.homework h where h.id = homework_id and h.teacher_id = auth.uid()));
drop policy if exists "hws_insert" on public.homework_students;
create policy "hws_insert" on public.homework_students for insert to authenticated with check (exists (select 1 from public.homework h where h.id = homework_id and h.teacher_id = auth.uid()) and exists (select 1 from public.students s join public.days d on d.id = s.day_id where s.id = student_id and d.teacher_id = auth.uid()));
drop policy if exists "hws_delete" on public.homework_students;
create policy "hws_delete" on public.homework_students for delete to authenticated using (exists (select 1 from public.homework h where h.id = homework_id and h.teacher_id = auth.uid()));
drop policy if exists "hwdone_select" on public.homework_done;
create policy "hwdone_select" on public.homework_done for select to authenticated using (exists (select 1 from public.homework h where h.id = homework_id and h.teacher_id = auth.uid()));

-- L'élève coche / décoche un devoir (vérifié avec son code)
create or replace function public.student_set_done(p_code text, p_hw uuid, p_done boolean)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare v_s public.students%rowtype; v_t uuid;
begin
  select * into v_s from public.students where upper(access_code) = upper(trim(p_code)) limit 1;
  if not found then return false; end if;
  select d.teacher_id into v_t from public.days d where d.id = v_s.day_id;
  if not exists (
    select 1 from public.homework h
    where h.id = p_hw and h.teacher_id = v_t
      and (h.target_all
           or exists (select 1 from public.homework_days x where x.homework_id = h.id and x.day_id = v_s.day_id)
           or exists (select 1 from public.homework_students y where y.homework_id = h.id and y.student_id = v_s.id))
  ) then return false; end if;
  if p_done then
    insert into public.homework_done (homework_id, student_id) values (p_hw, v_s.id) on conflict do nothing;
  else
    delete from public.homework_done where homework_id = p_hw and student_id = v_s.id;
  end if;
  return true;
end;
$$;
revoke all on function public.student_set_done(text, uuid, boolean) from public;
grant execute on function public.student_set_done(text, uuid, boolean) to anon, authenticated;

-- Le portail élève renvoie aussi les devoirs et les annonces ciblées sur lui
create or replace function public.student_portal(p_code text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_student public.students%rowtype;
  v_result jsonb;
begin
  select *
  into v_student
  from public.students
  where upper(access_code) = upper(trim(p_code))
  limit 1;

  if not found then
    return null;
  end if;

  select jsonb_build_object(
    'studentId', v_student.id,
    'studentName', v_student.name,
    'lessons',
      coalesce((
        select jsonb_agg(
          jsonb_build_object(
            'id', l.id,
            'title', l.title,
            'date', l.lesson_date,
            'note', l.note,
            'files', coalesce((
              select jsonb_agg(
                jsonb_build_object(
                  'id', f.id,
                  'name', f.name,
                  'path', f.path
                )
                order by f.created_at
              )
              from public.student_files f
              where f.lesson_id = l.id
            ), '[]'::jsonb),
            'links', coalesce((
              select jsonb_agg(
                jsonb_build_object(
                  'id', k.id,
                  'label', k.label,
                  'url', k.url
                )
                order by k.sort_order, k.created_at
              )
              from public.student_links k
              where k.lesson_id = l.id
            ), '[]'::jsonb)
          )
          order by l.lesson_date desc, l.created_at desc
        )
        from public.student_lessons l
        where l.student_id = v_student.id
      ), '[]'::jsonb)
    , 'announcements', coalesce((
        select jsonb_agg(
          jsonb_build_object('id', a.id, 'title', a.title, 'body', a.body, 'date', a.event_date, 'time', a.event_time)
          order by a.event_date nulls last, a.created_at desc
        )
        from public.announcements a
        join public.days d on d.id = v_student.day_id
        where a.teacher_id = d.teacher_id
          and (a.target_all or exists (
                select 1 from public.announcement_days ad
                where ad.announcement_id = a.id and ad.day_id = v_student.day_id)
                or exists (select 1 from public.announcement_students ast
                where ast.announcement_id = a.id and ast.student_id = v_student.id))
          and (a.event_date >= current_date
               or (a.event_date is null and a.created_at > now() - interval '90 days'))
      ), '[]'::jsonb)
    , 'homework', coalesce((
        select jsonb_agg(
          jsonb_build_object('id', h.id, 'title', h.title, 'body', h.body, 'due', h.due_date,
            'done', exists (select 1 from public.homework_done x where x.homework_id = h.id and x.student_id = v_student.id))
          order by (exists (select 1 from public.homework_done x2 where x2.homework_id = h.id and x2.student_id = v_student.id)),
                   h.due_date nulls last, h.created_at desc
        )
        from public.homework h
        join public.days d on d.id = v_student.day_id
        where h.teacher_id = d.teacher_id
          and (h.target_all
               or exists (select 1 from public.homework_days hd where hd.homework_id = h.id and hd.day_id = v_student.day_id)
               or exists (select 1 from public.homework_students hs where hs.homework_id = h.id and hs.student_id = v_student.id))
          and ((h.due_date is null and h.created_at > now() - interval '60 days')
               or h.due_date >= current_date - 14)
      ), '[]'::jsonb)
  )
  into v_result;

  return v_result;
end;
$$;

revoke all on function public.student_portal(text) from public;
grant execute on function public.student_portal(text) to anon, authenticated;

commit;
