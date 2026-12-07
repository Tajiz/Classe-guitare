-- ============================================================
-- ENVOIS DES ELEVES (audio / photo / vidéo) + devoirs "à rendre"
-- A exécuter UNE FOIS dans Supabase > SQL Editor > New query
-- (après supabase-annonces.sql et supabase-carnet.sql).
-- ============================================================
begin;

-- 1. Un devoir peut demander un envoi (enregistrement, photo, vidéo)
alter table public.homework add column if not exists wants_rendu boolean not null default false;

-- 2. Table des envois
do $$
declare ts text;
begin
  select format_type(atttypid, atttypmod) into ts from pg_attribute where attrelid = 'public.students'::regclass and attname = 'id';
  execute format('create table if not exists public.submissions (
    id uuid primary key default gen_random_uuid(),
    student_id %s not null references public.students(id) on delete cascade,
    teacher_id uuid not null references auth.users(id) on delete cascade,
    homework_id uuid references public.homework(id) on delete set null,
    path text not null unique,
    name text not null,
    mime text not null,
    size bigint not null default 0,
    kind text not null,
    message text not null default '''',
    status text not null default ''pending'',
    teacher_comment text not null default '''',
    seen_at timestamptz,
    created_at timestamptz not null default now())', ts);
end $$;

create index if not exists submissions_teacher_idx on public.submissions(teacher_id, created_at desc);
create index if not exists submissions_student_idx on public.submissions(student_id);
create index if not exists submissions_homework_idx on public.submissions(homework_id);

alter table public.submissions enable row level security;

-- Le professeur voit, commente et supprime les envois de SES élèves.
-- (Aucune insertion directe : les élèves passent par les fonctions ci-dessous.)
drop policy if exists "sub_select_own" on public.submissions;
create policy "sub_select_own" on public.submissions for select to authenticated using (teacher_id = auth.uid());
drop policy if exists "sub_update_own" on public.submissions;
create policy "sub_update_own" on public.submissions for update to authenticated using (teacher_id = auth.uid()) with check (teacher_id = auth.uid());
drop policy if exists "sub_delete_own" on public.submissions;
create policy "sub_delete_own" on public.submissions for delete to authenticated using (teacher_id = auth.uid());

-- 3. Espace de stockage PRIVE (seul le professeur peut lire les fichiers)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('rendus', 'rendus', false, 52428800, array['image/*', 'audio/*', 'video/*'])
on conflict (id) do update
  set public = false,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- Un fichier ne peut être déposé que sur un emplacement réservé juste avant par l'élève (code vérifié).
create or replace function public.rendu_upload_allowed(p_name text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.submissions s
    where s.path = p_name and s.status = 'pending' and s.created_at > now() - interval '2 hours'
  );
$$;
revoke all on function public.rendu_upload_allowed(text) from public;
grant execute on function public.rendu_upload_allowed(text) to anon, authenticated;

drop policy if exists "rendus_student_insert" on storage.objects;
drop policy if exists "rendus_teacher_select" on storage.objects;
drop policy if exists "rendus_teacher_delete" on storage.objects;

create policy "rendus_student_insert" on storage.objects for insert to anon, authenticated
with check (bucket_id = 'rendus' and public.rendu_upload_allowed(name));

create policy "rendus_teacher_select" on storage.objects for select to authenticated
using (bucket_id = 'rendus' and exists (
  select 1 from public.submissions s where s.path = storage.objects.name and s.teacher_id = auth.uid()));

create policy "rendus_teacher_delete" on storage.objects for delete to authenticated
using (bucket_id = 'rendus' and exists (
  select 1 from public.submissions s where s.path = storage.objects.name and s.teacher_id = auth.uid()));

-- 4. L'élève réserve un emplacement d'envoi (vérifié avec son code)
create or replace function public.student_start_rendu(p_code text, p_hw uuid, p_name text, p_mime text, p_size bigint, p_message text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_s public.students%rowtype;
  v_t uuid;
  v_mime text;
  v_kind text;
  v_name text;
  v_path text;
  v_id uuid;
begin
  select * into v_s from public.students where upper(access_code) = upper(trim(p_code)) limit 1;
  if not found then raise exception 'Identifiant introuvable.'; end if;
  select d.teacher_id into v_t from public.days d where d.id = v_s.day_id;

  v_mime := lower(trim(split_part(coalesce(p_mime, ''), ';', 1)));
  v_kind := split_part(v_mime, '/', 1);
  if v_kind not in ('image', 'audio', 'video') then
    raise exception 'Type de fichier non accepté (photo, audio ou vidéo uniquement).';
  end if;
  if coalesce(p_size, 0) <= 0 or p_size > 52428800 then
    raise exception 'Fichier trop lourd (50 Mo maximum).';
  end if;

  if p_hw is not null and not exists (
    select 1 from public.homework h
    where h.id = p_hw and h.teacher_id = v_t
      and (h.target_all
           or exists (select 1 from public.homework_days x where x.homework_id = h.id and x.day_id = v_s.day_id)
           or exists (select 1 from public.homework_students y where y.homework_id = h.id and y.student_id = v_s.id))
  ) then
    raise exception 'Devoir introuvable.';
  end if;

  -- Nettoyage des anciens envois interrompus
  update public.submissions s set status = 'sent'
   where s.student_id = v_s.id and s.status = 'pending' and s.created_at < now() - interval '2 hours'
     and exists (select 1 from storage.objects o where o.bucket_id = 'rendus' and o.name = s.path);
  delete from public.submissions
   where student_id = v_s.id and status = 'pending' and created_at < now() - interval '2 hours';

  if (select count(*) from public.submissions where student_id = v_s.id and created_at > now() - interval '1 day') >= 30 then
    raise exception 'Trop d''envois aujourd''hui. Réessaie demain.';
  end if;

  v_name := left(coalesce(nullif(trim(p_name), ''), 'fichier'), 150);
  v_path := v_s.id::text || '/' || gen_random_uuid()::text || '-'
            || left(regexp_replace(v_name, '[^a-zA-Z0-9._-]+', '_', 'g'), 80);

  insert into public.submissions (student_id, teacher_id, homework_id, path, name, mime, size, kind, message)
  values (v_s.id, v_t, p_hw, v_path, v_name, v_mime, p_size, v_kind, left(coalesce(p_message, ''), 2000))
  returning id into v_id;

  return jsonb_build_object('id', v_id, 'path', v_path);
end;
$$;
revoke all on function public.student_start_rendu(text, uuid, text, text, bigint, text) from public;
grant execute on function public.student_start_rendu(text, uuid, text, text, bigint, text) to anon, authenticated;

-- 5. L'élève confirme que le fichier est bien arrivé (le devoir est alors coché "fait")
create or replace function public.student_confirm_rendu(p_code text, p_id uuid)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare v_s public.students%rowtype; v_hw uuid;
begin
  select * into v_s from public.students where upper(access_code) = upper(trim(p_code)) limit 1;
  if not found then return false; end if;

  update public.submissions s
     set status = 'sent', created_at = now()
   where s.id = p_id and s.student_id = v_s.id and s.status = 'pending'
     and exists (select 1 from storage.objects o where o.bucket_id = 'rendus' and o.name = s.path)
  returning s.homework_id into v_hw;
  if not found then return false; end if;

  if v_hw is not null then
    insert into public.homework_done (homework_id, student_id) values (v_hw, v_s.id) on conflict do nothing;
  end if;
  return true;
end;
$$;
revoke all on function public.student_confirm_rendu(text, uuid) from public;
grant execute on function public.student_confirm_rendu(text, uuid) to anon, authenticated;

-- 6. Le portail élève renvoie aussi : devoirs "à rendre" + historique des envois + retours du prof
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
                jsonb_build_object('id', f.id, 'name', f.name, 'path', f.path)
                order by f.created_at
              )
              from public.student_files f
              where f.lesson_id = l.id
            ), '[]'::jsonb),
            'links', coalesce((
              select jsonb_agg(
                jsonb_build_object('id', k.id, 'label', k.label, 'url', k.url)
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
            'done', exists (select 1 from public.homework_done x where x.homework_id = h.id and x.student_id = v_student.id),
            'rendu', h.wants_rendu,
            'sent', (select count(*) from public.submissions sb
                     where sb.homework_id = h.id and sb.student_id = v_student.id and sb.status = 'sent'))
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
    , 'rendus', coalesce((
        select jsonb_agg(
          jsonb_build_object('id', s.id, 'name', s.name, 'kind', s.kind, 'date', s.created_at,
            'hw', s.homework_id, 'hwTitle', h.title, 'message', s.message,
            'comment', s.teacher_comment, 'seen', s.seen_at is not null)
          order by s.created_at desc
        )
        from public.submissions s
        left join public.homework h on h.id = s.homework_id
        where s.student_id = v_student.id and s.status = 'sent'
          and s.created_at > now() - interval '180 days'
      ), '[]'::jsonb)
  )
  into v_result;

  return v_result;
end;
$$;

revoke all on function public.student_portal(text) from public;
grant execute on function public.student_portal(text) to anon, authenticated;

commit;
