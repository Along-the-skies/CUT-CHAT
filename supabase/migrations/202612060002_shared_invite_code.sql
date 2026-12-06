-- Allow any email address to register with the shared code. The signup trigger
-- still enforces the five-profile limit under an advisory transaction lock.
create table if not exists public.shared_invite_code (
  id boolean primary key default true check (id),
  code_hash text not null,
  updated_at timestamptz not null default now()
);

alter table public.shared_invite_code enable row level security;
revoke all on public.shared_invite_code from anon, authenticated;

create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  shared_code_hash text;
  total_members integer;
  uname text;
  group_id uuid;
begin
  perform pg_advisory_xact_lock(7142035);
  select count(*) into total_members from public.profiles;
  if total_members >= 5 then raise exception 'NEXUS is full'; end if;

  select code_hash into shared_code_hash
  from public.shared_invite_code where id = true for update;
  if not found or shared_code_hash <> encode(
    extensions.digest(coalesce(new.raw_user_meta_data->>'invitation_code', ''), 'sha256'),
    'hex'
  ) then
    raise exception 'A valid invitation code is required';
  end if;

  uname := lower(regexp_replace(split_part(coalesce(new.raw_user_meta_data->>'username',split_part(new.email,'@',1)),' ',1),'[^a-zA-Z0-9_]','','g'));
  uname := left(uname,18) || '_' || left(replace(new.id::text,'-',''),5);
  insert into public.profiles(id,username,display_name)
  values(new.id,uname,left(coalesce(new.raw_user_meta_data->>'display_name',split_part(new.email,'@',1)),50));
  insert into public.user_settings(user_id) values(new.id);

  select id into group_id from public.conversations where kind='group' order by created_at limit 1;
  if group_id is not null then
    insert into public.conversation_members(conversation_id,user_id,role)
    values(group_id,new.id,case when not exists(select 1 from public.conversation_members where conversation_id=group_id) then 'admin' else 'member' end);
  end if;
  return new;
end $$;

-- Set or replace the code hash in the Supabase SQL editor. Do not commit the
-- actual code: insert it into the digest expression there.
-- insert into public.shared_invite_code(id, code_hash)
-- values (true, encode(extensions.digest('YOUR_SHARED_CODE', 'sha256'), 'hex'))
-- on conflict (id) do update set code_hash=excluded.code_hash, updated_at=now();

