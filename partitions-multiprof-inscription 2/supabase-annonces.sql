-- ============================================================
-- ANNONCES ET AGENDA (par jour / école)
-- A exécuter UNE FOIS dans Supabase > SQL Editor > New query.
-- ============================================================
begin;

create table if not exists public.announcements (
  id uuid primary key default gen_random_uuid(),
  teacher_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  title text not null,
  body text not null default '',
  event_date date,
  event_time text,
  target_all boolean not null default false,
  created_at timestamptz not null default now()
);

do $$
declare t text;
begin
  select format_type(atttypid, atttypmod) into t
  from pg_attribute where attrelid = 'public.days'::regclass and attname = 'id';
  execute format('create table if not exists public.announcement_days (
    announcement_id uuid not null references public.announcements(id) on delete cascade,
    day_id %s not null references public.days(id) on delete cascade,
    primary key (announcement_id, day_id))', t);
end $$;

alter table public.announcements enable row level security;
alter table public.announcement_days enable row level security;

drop policy if exists "ann_select_own" on public.announcements;
drop policy if exists "ann_insert_own" on public.announcements;
drop policy if exists "ann_update_own" on public.announcements;
drop policy if exists "ann_delete_own" on public.announcements;
create policy "ann_select_own" on public.announcements for select to authenticated using (teacher_id = auth.uid());
create policy "ann_insert_own" on public.announcements for insert to authenticated with check (teacher_id = auth.uid());
create policy "ann_update_own" on public.announcements for update to authenticated using (teacher_id = auth.uid()) with check (teacher_id = auth.uid());
create policy "ann_delete_own" on public.announcements for delete to authenticated using (teacher_id = auth.uid());

drop policy if exists "annd_select_own" on public.announcement_days;
drop policy if exists "annd_insert_own" on public.announcement_days;
drop policy if exists "annd_delete_own" on public.announcement_days;
create policy "annd_select_own" on public.announcement_days for select to authenticated
  using (exists (select 1 from public.announcements a where a.id = announcement_id and a.teacher_id = auth.uid()));
create policy "annd_insert_own" on public.announcement_days for insert to authenticated
  with check (exists (select 1 from public.announcements a where a.id = announcement_id and a.teacher_id = auth.uid())
              and exists (select 1 from public.days d where d.id = day_id and d.teacher_id = auth.uid()));
create policy "annd_delete_own" on public.announcement_days for delete to authenticated
  using (exists (select 1 from public.announcements a where a.id = announcement_id and a.teacher_id = auth.uid()));

-- Le portail élève renvoie maintenant aussi les annonces qui le concernent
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
                where ad.announcement_id = a.id and ad.day_id = v_student.day_id))
          and (a.event_date >= current_date
               or (a.event_date is null and a.created_at > now() - interval '90 days'))
      ), '[]'::jsonb)
  )
  into v_result;

  return v_result;
end;
$$;

revoke all on function public.student_portal(text) from public;
grant execute on function public.student_portal(text) to anon, authenticated;

commit;
