
-- ============================================================
-- PARTITIONS - MISE A JOUR MULTI-PROFESSEURS
-- A exécuter UNE FOIS dans Supabase > SQL Editor > New query.
-- Chaque professeur (utilisateur Supabase Auth) ne voit ensuite
-- que ses propres jours, élèves, cours, liens et partitions.
-- ============================================================

begin;

-- 1. Paramètres personnels de chaque professeur
create table if not exists public.teacher_settings (
  user_id uuid primary key references auth.users(id) on delete cascade,
  text_color text not null default '#e9d9a6',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.teacher_settings enable row level security;

drop policy if exists "teacher_settings_select_own" on public.teacher_settings;
create policy "teacher_settings_select_own"
on public.teacher_settings for select
to authenticated
using (user_id = auth.uid());

drop policy if exists "teacher_settings_insert_own" on public.teacher_settings;
create policy "teacher_settings_insert_own"
on public.teacher_settings for insert
to authenticated
with check (user_id = auth.uid());

drop policy if exists "teacher_settings_update_own" on public.teacher_settings;
create policy "teacher_settings_update_own"
on public.teacher_settings for update
to authenticated
using (user_id = auth.uid())
with check (user_id = auth.uid());

-- 2. Propriétaire des jours
alter table public.days add column if not exists teacher_id uuid references auth.users(id) on delete cascade;

-- Si le site contient déjà quelques données, on les attribue au premier
-- compte professeur créé. Dans ton cas le site est actuellement vide.
update public.days
set teacher_id = (select id from auth.users order by created_at asc limit 1)
where teacher_id is null;

alter table public.days alter column teacher_id set default auth.uid();

-- Si aucune ligne existante n'empêche le NOT NULL, on le force.
do $$
begin
  if not exists (select 1 from public.days where teacher_id is null) then
    alter table public.days alter column teacher_id set not null;
  end if;
end $$;

create index if not exists days_teacher_id_idx on public.days(teacher_id);

alter table public.days enable row level security;

drop policy if exists "days_teacher_all" on public.days;
drop policy if exists "days_select_own" on public.days;
drop policy if exists "days_insert_own" on public.days;
drop policy if exists "days_update_own" on public.days;
drop policy if exists "days_delete_own" on public.days;

create policy "days_select_own"
on public.days for select to authenticated
using (teacher_id = auth.uid());

create policy "days_insert_own"
on public.days for insert to authenticated
with check (teacher_id = auth.uid());

create policy "days_update_own"
on public.days for update to authenticated
using (teacher_id = auth.uid())
with check (teacher_id = auth.uid());

create policy "days_delete_own"
on public.days for delete to authenticated
using (teacher_id = auth.uid());

-- 3. Sécurité élèves : accès uniquement si leur jour appartient au professeur
alter table public.students enable row level security;

drop policy if exists "students_teacher_all" on public.students;
drop policy if exists "students_select_own" on public.students;
drop policy if exists "students_insert_own" on public.students;
drop policy if exists "students_update_own" on public.students;
drop policy if exists "students_delete_own" on public.students;

create policy "students_select_own"
on public.students for select to authenticated
using (exists (
  select 1 from public.days d
  where d.id = students.day_id and d.teacher_id = auth.uid()
));

create policy "students_insert_own"
on public.students for insert to authenticated
with check (exists (
  select 1 from public.days d
  where d.id = students.day_id and d.teacher_id = auth.uid()
));

create policy "students_update_own"
on public.students for update to authenticated
using (exists (
  select 1 from public.days d
  where d.id = students.day_id and d.teacher_id = auth.uid()
))
with check (exists (
  select 1 from public.days d
  where d.id = students.day_id and d.teacher_id = auth.uid()
));

create policy "students_delete_own"
on public.students for delete to authenticated
using (exists (
  select 1 from public.days d
  where d.id = students.day_id and d.teacher_id = auth.uid()
));

-- 4. Sécurité des cours
alter table public.student_lessons enable row level security;

drop policy if exists "student_lessons_teacher_all" on public.student_lessons;
drop policy if exists "student_lessons_select_own" on public.student_lessons;
drop policy if exists "student_lessons_insert_own" on public.student_lessons;
drop policy if exists "student_lessons_update_own" on public.student_lessons;
drop policy if exists "student_lessons_delete_own" on public.student_lessons;

create policy "student_lessons_select_own"
on public.student_lessons for select to authenticated
using (exists (
  select 1 from public.students s
  join public.days d on d.id = s.day_id
  where s.id = student_lessons.student_id and d.teacher_id = auth.uid()
));

create policy "student_lessons_insert_own"
on public.student_lessons for insert to authenticated
with check (exists (
  select 1 from public.students s
  join public.days d on d.id = s.day_id
  where s.id = student_lessons.student_id and d.teacher_id = auth.uid()
));

create policy "student_lessons_update_own"
on public.student_lessons for update to authenticated
using (exists (
  select 1 from public.students s
  join public.days d on d.id = s.day_id
  where s.id = student_lessons.student_id and d.teacher_id = auth.uid()
))
with check (exists (
  select 1 from public.students s
  join public.days d on d.id = s.day_id
  where s.id = student_lessons.student_id and d.teacher_id = auth.uid()
));

create policy "student_lessons_delete_own"
on public.student_lessons for delete to authenticated
using (exists (
  select 1 from public.students s
  join public.days d on d.id = s.day_id
  where s.id = student_lessons.student_id and d.teacher_id = auth.uid()
));

-- 5. Sécurité des liens
alter table public.student_links enable row level security;

drop policy if exists "student_links_teacher_all" on public.student_links;
drop policy if exists "student_links_select_own" on public.student_links;
drop policy if exists "student_links_insert_own" on public.student_links;
drop policy if exists "student_links_update_own" on public.student_links;
drop policy if exists "student_links_delete_own" on public.student_links;

create policy "student_links_select_own"
on public.student_links for select to authenticated
using (exists (
  select 1 from public.students s
  join public.days d on d.id = s.day_id
  where s.id = student_links.student_id and d.teacher_id = auth.uid()
));

create policy "student_links_insert_own"
on public.student_links for insert to authenticated
with check (exists (
  select 1 from public.students s
  join public.days d on d.id = s.day_id
  where s.id = student_links.student_id and d.teacher_id = auth.uid()
));

create policy "student_links_update_own"
on public.student_links for update to authenticated
using (exists (
  select 1 from public.students s
  join public.days d on d.id = s.day_id
  where s.id = student_links.student_id and d.teacher_id = auth.uid()
))
with check (exists (
  select 1 from public.students s
  join public.days d on d.id = s.day_id
  where s.id = student_links.student_id and d.teacher_id = auth.uid()
));

create policy "student_links_delete_own"
on public.student_links for delete to authenticated
using (exists (
  select 1 from public.students s
  join public.days d on d.id = s.day_id
  where s.id = student_links.student_id and d.teacher_id = auth.uid()
));

-- 6. Sécurité des métadonnées de fichiers
alter table public.student_files enable row level security;

drop policy if exists "student_files_teacher_all" on public.student_files;
drop policy if exists "student_files_select_own" on public.student_files;
drop policy if exists "student_files_insert_own" on public.student_files;
drop policy if exists "student_files_update_own" on public.student_files;
drop policy if exists "student_files_delete_own" on public.student_files;

create policy "student_files_select_own"
on public.student_files for select to authenticated
using (exists (
  select 1 from public.students s
  join public.days d on d.id = s.day_id
  where s.id = student_files.student_id and d.teacher_id = auth.uid()
));

create policy "student_files_insert_own"
on public.student_files for insert to authenticated
with check (exists (
  select 1 from public.students s
  join public.days d on d.id = s.day_id
  where s.id = student_files.student_id and d.teacher_id = auth.uid()
));

create policy "student_files_update_own"
on public.student_files for update to authenticated
using (exists (
  select 1 from public.students s
  join public.days d on d.id = s.day_id
  where s.id = student_files.student_id and d.teacher_id = auth.uid()
))
with check (exists (
  select 1 from public.students s
  join public.days d on d.id = s.day_id
  where s.id = student_files.student_id and d.teacher_id = auth.uid()
));

create policy "student_files_delete_own"
on public.student_files for delete to authenticated
using (exists (
  select 1 from public.students s
  join public.days d on d.id = s.day_id
  where s.id = student_files.student_id and d.teacher_id = auth.uid()
));

-- 7. Codes élèves globalement uniques
create unique index if not exists students_access_code_unique_idx
on public.students (upper(access_code));

-- 8. Portail élève : la fonction publique ne renvoie que l'élève correspondant au code.
-- SECURITY DEFINER permet à l'élève anonyme de consulter uniquement ce que cette fonction renvoie.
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
  )
  into v_result;

  return v_result;
end;
$$;

revoke all on function public.student_portal(text) from public;
grant execute on function public.student_portal(text) to anon, authenticated;

-- 9. Stockage PDF : le bucket reste public pour que l'élève puisse ouvrir sa partition.
-- Les écritures/suppressions restent réservées aux professeurs connectés.
-- On remplace les anciennes règles d'écriture si elles existent.
drop policy if exists "partition_upload_authenticated" on storage.objects;
drop policy if exists "partition_update_authenticated" on storage.objects;
drop policy if exists "partition_delete_authenticated" on storage.objects;
drop policy if exists "partition_teacher_insert" on storage.objects;
drop policy if exists "partition_teacher_update" on storage.objects;
drop policy if exists "partition_teacher_delete" on storage.objects;

create policy "partition_teacher_insert"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'partitions'
  and exists (
    select 1
    from public.students s
    join public.days d on d.id = s.day_id
    where s.id::text = (storage.foldername(storage.objects.name))[1]
      and d.teacher_id = auth.uid()
  )
);

create policy "partition_teacher_update"
on storage.objects for update to authenticated
using (
  bucket_id = 'partitions'
  and exists (
    select 1
    from public.students s
    join public.days d on d.id = s.day_id
    where s.id::text = (storage.foldername(storage.objects.name))[1]
      and d.teacher_id = auth.uid()
  )
)
with check (
  bucket_id = 'partitions'
  and exists (
    select 1
    from public.students s
    join public.days d on d.id = s.day_id
    where s.id::text = (storage.foldername(storage.objects.name))[1]
      and d.teacher_id = auth.uid()
  )
);

create policy "partition_teacher_delete"
on storage.objects for delete to authenticated
using (
  bucket_id = 'partitions'
  and exists (
    select 1
    from public.students s
    join public.days d on d.id = s.day_id
    where s.id::text = (storage.foldername(storage.objects.name))[1]
      and d.teacher_id = auth.uid()
  )
);

commit;

-- FIN
