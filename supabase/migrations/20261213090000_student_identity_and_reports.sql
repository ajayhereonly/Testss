-- Student identity and teacher-visible test reports.
-- Applied to the connected Supabase project on 2026-12-13.

alter table public."Students" rename column "Full_name" to full_name;
alter table public."Students" rename column "Email" to email;
alter table public."Students" rename column "Mobile" to mobile;

create schema if not exists private;

create or replace function private.sync_student_profile_from_auth()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if coalesce(new.raw_app_meta_data->>'role', new.raw_app_meta_data->>'app_role', '') <> 'teacher' then
    insert into public."Students" (user_id, full_name, email, mobile)
    values (
      new.id,
      nullif(trim(coalesce(new.raw_user_meta_data->>'full_name', '')), ''),
      new.email,
      nullif(trim(coalesce(new.raw_user_meta_data->>'mobile', '')), '')
    )
    on conflict (user_id) do update set
      full_name = coalesce(nullif(trim(excluded.full_name), ''), public."Students".full_name),
      email = coalesce(excluded.email, public."Students".email),
      mobile = coalesce(nullif(trim(excluded.mobile), ''), public."Students".mobile);
  end if;
  return new;
end;
$$;

revoke all on function private.sync_student_profile_from_auth() from public, anon, authenticated;

drop trigger if exists on_auth_user_profile_sync on auth.users;
create trigger on_auth_user_profile_sync
after insert or update of email, raw_user_meta_data, raw_app_meta_data
on auth.users
for each row execute function private.sync_student_profile_from_auth();

insert into public."Students" (user_id, full_name, email, mobile)
select
  u.id,
  nullif(trim(coalesce(u.raw_user_meta_data->>'full_name', '')), ''),
  u.email,
  nullif(trim(coalesce(u.raw_user_meta_data->>'mobile', '')), '')
from auth.users u
where coalesce(u.raw_app_meta_data->>'role', u.raw_app_meta_data->>'app_role', '') <> 'teacher'
on conflict (user_id) do update set
  full_name = coalesce(nullif(trim(excluded.full_name), ''), public."Students".full_name),
  email = coalesce(excluded.email, public."Students".email),
  mobile = coalesce(nullif(trim(excluded.mobile), ''), public."Students".mobile);

drop policy if exists students_select_for_test_teachers on public."Students";
create policy students_select_for_test_teachers
on public."Students"
for select
to authenticated
using (
  coalesce(
    (select auth.jwt())->'app_metadata'->>'role',
    (select auth.jwt())->'app_metadata'->>'app_role',
    ''
  ) = 'teacher'
  and exists (
    select 1
    from public.test_attempts a
    join public.academy_tests t on t.id = a.test_id
    where a.student_id = "Students".user_id
      and t.created_by = (select auth.uid())
  )
);
