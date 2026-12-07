create extension if not exists pgcrypto with schema extensions;

create table public.invitations (
  id uuid primary key default gen_random_uuid(),
  email text not null,
  code_hash text not null,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '14 days',
  accepted_at timestamptz,
  accepted_by uuid references auth.users(id) on delete set null,
  created_by uuid references auth.users(id) on delete set null,
  unique(email), unique(code_hash)
);
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text not null unique check (username ~ '^[a-z0-9_]{3,24}$'),
  display_name text not null default 'New member' check (char_length(display_name) between 1 and 50),
  avatar_url text, bio text not null default '' check (char_length(bio) <= 240),
  status text not null default '' check (char_length(status) <= 80),
  last_seen_at timestamptz, created_at timestamptz not null default now()
);
create table public.conversations (
  id uuid primary key default gen_random_uuid(),
  kind text not null check(kind in ('direct','group')),
  name text, description text not null default '', avatar_url text,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  check(kind <> 'group' or name is not null)
);
create table public.conversation_members (
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  role text not null default 'member' check(role in ('admin','member')),
  joined_at timestamptz not null default now(), muted_until timestamptz,
  primary key(conversation_id,user_id)
);
create table public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id uuid not null references auth.users(id) on delete cascade,
  body text not null check(char_length(body) between 1 and 10000),
  reply_to uuid references public.messages(id) on delete set null,
  forwarded_from uuid references public.messages(id) on delete set null,
  edited_at timestamptz, expires_at timestamptz,
  created_at timestamptz not null default now(), deleted_at timestamptz
);
create table public.message_reactions (
  message_id uuid not null references public.messages(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  emoji text not null check(char_length(emoji) between 1 and 16),
  created_at timestamptz not null default now(), primary key(message_id,user_id,emoji)
);
create table public.attachments (
  id uuid primary key default gen_random_uuid(), message_id uuid not null references public.messages(id) on delete cascade,
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  uploader_id uuid not null references auth.users(id) on delete cascade,
  storage_path text not null unique, file_name text not null, mime_type text not null, size_bytes bigint not null check(size_bytes between 1 and 26214400), created_at timestamptz not null default now()
);
create table public.message_reads (
  message_id uuid not null references public.messages(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  read_at timestamptz not null default now(), primary key(message_id,user_id)
);
create table public.message_pins (
  message_id uuid primary key references public.messages(id) on delete cascade,
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  pinned_by uuid not null references auth.users(id) on delete cascade, created_at timestamptz not null default now()
);
create table public.saved_messages (
  user_id uuid not null references auth.users(id) on delete cascade,
  message_id uuid not null references public.messages(id) on delete cascade,
  created_at timestamptz not null default now(), primary key(user_id,message_id)
);
create table public.notifications (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
  kind text not null, conversation_id uuid references public.conversations(id) on delete cascade,
  message_id uuid references public.messages(id) on delete cascade,
  actor_id uuid references auth.users(id) on delete set null, read_at timestamptz, created_at timestamptz not null default now()
);
create table public.blocks (
  blocker_id uuid not null references auth.users(id) on delete cascade,
  blocked_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(), primary key(blocker_id,blocked_id), check(blocker_id <> blocked_id)
);
create table public.user_settings (
  user_id uuid primary key references auth.users(id) on delete cascade,
  theme text not null default 'dark' check(theme in ('dark','light','system')),
  accent text not null default '#9bf0d1', reduced_motion boolean not null default false,
  sound_enabled boolean not null default true, browser_notifications boolean not null default false,
  profile_visibility text not null default 'members' check(profile_visibility in ('members','nobody')),
  last_seen_visibility text not null default 'members' check(last_seen_visibility in ('members','nobody'))
);
create index messages_conversation_created_idx on public.messages(conversation_id,created_at desc);
create index messages_search_idx on public.messages using gin(to_tsvector('simple', body));
create index notifications_user_unread_idx on public.notifications(user_id,created_at desc) where read_at is null;
create index conversation_members_user_idx on public.conversation_members(user_id,conversation_id);
create index attachments_conversation_idx on public.attachments(conversation_id,created_at desc);

insert into public.conversations(kind,name,description) values ('group','The Circle','Your private group space.') on conflict do nothing;

create or replace function public.is_conversation_member(target uuid, member uuid default auth.uid())
returns boolean language sql stable security definer set search_path = '' as $$
  select exists(select 1 from public.conversation_members cm where cm.conversation_id=target and cm.user_id=member)
$$;
create or replace function public.is_group_admin(target uuid, member uuid default auth.uid())
returns boolean language sql stable security definer set search_path = '' as $$
  select exists(select 1 from public.conversation_members cm join public.conversations c on c.id=cm.conversation_id where cm.conversation_id=target and cm.user_id=member and cm.role='admin' and c.kind='group')
$$;

create or replace function public.handle_new_user() returns trigger language plpgsql security definer set search_path = '' as $$
declare inv public.invitations%rowtype; total_members integer; uname text; group_id uuid;
begin
  perform pg_advisory_xact_lock(7142035);
  select count(*) into total_members from public.profiles;
  if total_members >= 5 then raise exception 'NEXUS is full'; end if;
  select * into inv from public.invitations where lower(email)=lower(new.email) and code_hash=encode(extensions.digest(coalesce(new.raw_user_meta_data->>'invitation_code',''),'sha256'),'hex') and accepted_at is null and expires_at > now() for update;
  if not found then raise exception 'A valid invitation is required'; end if;
  uname := lower(regexp_replace(split_part(coalesce(new.raw_user_meta_data->>'username',split_part(new.email,'@',1)),' ',1),'[^a-zA-Z0-9_]','','g'));
  uname := left(uname,18) || '_' || left(replace(new.id::text,'-',''),5);
  insert into public.profiles(id,username,display_name) values(new.id,uname,left(coalesce(new.raw_user_meta_data->>'display_name',split_part(new.email,'@',1)),50));
  insert into public.user_settings(user_id) values(new.id);
  update public.invitations set accepted_at=now(),accepted_by=new.id where id=inv.id;
  select id into group_id from public.conversations where kind='group' order by created_at limit 1;
  if group_id is not null then
    insert into public.conversation_members(conversation_id,user_id,role) values(group_id,new.id,case when not exists(select 1 from public.conversation_members where conversation_id=group_id) then 'admin' else 'member' end);
  end if;
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users for each row execute function public.handle_new_user();
create or replace function public.touch_conversation() returns trigger language plpgsql security definer set search_path = '' as $$
begin update public.conversations set updated_at=now() where id=new.conversation_id; return new; end $$;
create trigger on_message_created after insert on public.messages for each row execute function public.touch_conversation();
create or replace function public.notify_conversation_members() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.notifications(user_id,kind,conversation_id,message_id,actor_id)
  select cm.user_id,'message',new.conversation_id,new.id,new.sender_id
  from public.conversation_members cm
  where cm.conversation_id=new.conversation_id and cm.user_id<>new.sender_id
    and (cm.muted_until is null or cm.muted_until<=now());
  return new;
end $$;
create trigger notify_members_on_message after insert on public.messages for each row execute function public.notify_conversation_members();
create or replace function public.protect_message_update() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.id <> old.id or new.conversation_id <> old.conversation_id or new.sender_id <> old.sender_id or new.created_at <> old.created_at or new.reply_to is distinct from old.reply_to or new.forwarded_from is distinct from old.forwarded_from then
    raise exception 'Message identity and delivery fields cannot be changed';
  end if;
  return new;
end $$;
create trigger protect_message_update before update on public.messages for each row execute function public.protect_message_update();
create or replace function public.limit_message_rate() returns trigger language plpgsql security definer set search_path = '' as $$
declare recent_count integer;
begin
  perform pg_advisory_xact_lock(hashtext(new.sender_id::text));
  select count(*) into recent_count from public.messages where sender_id=new.sender_id and created_at > now()-interval '10 seconds';
  if recent_count >= 12 then raise exception 'Please wait a moment before sending more messages'; end if;
  return new;
end $$;
create trigger limit_message_rate before insert on public.messages for each row execute function public.limit_message_rate();
create or replace function public.protect_membership_update() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.conversation_id <> old.conversation_id or new.user_id <> old.user_id then raise exception 'Conversation membership identity cannot be changed'; end if;
  if new.role <> old.role and not public.is_group_admin(old.conversation_id) then raise exception 'Only a group administrator may change member roles'; end if;
  return new;
end $$;
create trigger protect_membership_update before update on public.conversation_members for each row execute function public.protect_membership_update();

create or replace function public.start_direct(other_user uuid) returns uuid language plpgsql security definer set search_path = '' as $$
declare result uuid; a uuid; b uuid;
begin
  if auth.uid() is null or other_user=auth.uid() or not exists(select 1 from public.profiles where id=other_user) then raise exception 'Invalid member'; end if;
  if exists(select 1 from public.blocks where (blocker_id=auth.uid() and blocked_id=other_user) or (blocker_id=other_user and blocked_id=auth.uid())) then raise exception 'This conversation is unavailable'; end if;
  a := least(auth.uid(),other_user); b := greatest(auth.uid(),other_user);
  perform pg_advisory_xact_lock(hashtext(a::text || b::text));
  select c.id into result from public.conversations c where c.kind='direct' and exists(select 1 from public.conversation_members x where x.conversation_id=c.id and x.user_id=a) and exists(select 1 from public.conversation_members y where y.conversation_id=c.id and y.user_id=b) and (select count(*) from public.conversation_members z where z.conversation_id=c.id)=2 limit 1;
  if result is null then insert into public.conversations(kind,created_by) values('direct',auth.uid()) returning id into result; insert into public.conversation_members(conversation_id,user_id) values(result,a),(result,b); end if;
  return result;
end $$;
create or replace function public.set_conversation_muted(target uuid, should_mute boolean) returns void language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null or not public.is_conversation_member(target) then raise exception 'Conversation unavailable'; end if;
  update public.conversation_members set muted_until=case when should_mute then now()+interval '365 days' else null end where conversation_id=target and user_id=auth.uid();
end $$;
create or replace function public.mark_conversation_read(target uuid) returns void language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null or not public.is_conversation_member(target) then raise exception 'Conversation unavailable'; end if;
  insert into public.message_reads(message_id,user_id,read_at)
  select m.id,auth.uid(),now() from public.messages m
  where m.conversation_id=target and m.sender_id<>auth.uid() and m.deleted_at is null
  on conflict(message_id,user_id) do nothing;
end $$;
create or replace function public.unread_counts() returns table(conversation_id uuid, unread_count bigint) language sql stable security definer set search_path = '' as $$
  select cm.conversation_id,count(m.id)::bigint
  from public.conversation_members cm
  join public.messages m on m.conversation_id=cm.conversation_id and m.sender_id<>auth.uid() and m.deleted_at is null
  where cm.user_id=auth.uid()
    and not exists(select 1 from public.message_reads r where r.message_id=m.id and r.user_id=auth.uid())
  group by cm.conversation_id
$$;
create or replace function public.mark_notifications_read() returns void language sql security definer set search_path = '' as $$
  update public.notifications set read_at=now() where user_id=auth.uid() and read_at is null;
$$;

alter table public.profiles enable row level security;
alter table public.invitations enable row level security;
alter table public.conversations enable row level security;
alter table public.conversation_members enable row level security;
alter table public.messages enable row level security;
alter table public.message_reactions enable row level security;
alter table public.attachments enable row level security;
alter table public.message_reads enable row level security;
alter table public.message_pins enable row level security;
alter table public.saved_messages enable row level security;
alter table public.notifications enable row level security;
alter table public.blocks enable row level security;
alter table public.user_settings enable row level security;

create policy "Members can see profiles" on public.profiles for select to authenticated using (exists(select 1 from public.conversation_members mine join public.conversation_members theirs on theirs.conversation_id=mine.conversation_id where mine.user_id=auth.uid() and theirs.user_id=id) or id=auth.uid());
create policy "Users update own profile" on public.profiles for update to authenticated using(id=auth.uid()) with check(id=auth.uid());
create policy "Conversations visible to members" on public.conversations for select to authenticated using(public.is_conversation_member(id));
create policy "Members list members" on public.conversation_members for select to authenticated using(public.is_conversation_member(conversation_id));
create policy "Users update own conversation preferences" on public.conversation_members for update to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
create policy "User joins self to group" on public.conversation_members for insert to authenticated with check(user_id=auth.uid() and exists(select 1 from public.conversations c where c.id=conversation_id and c.kind='group'));
create policy "Group admins manage membership" on public.conversation_members for delete to authenticated using(public.is_group_admin(conversation_id));
create policy "Messages visible to members" on public.messages for select to authenticated using(public.is_conversation_member(conversation_id));
create policy "Members send as self" on public.messages for insert to authenticated with check(sender_id=auth.uid() and public.is_conversation_member(conversation_id) and edited_at is null and deleted_at is null and (reply_to is null or exists(select 1 from public.messages parent where parent.id=reply_to and parent.conversation_id=conversation_id)));
create policy "Authors edit or delete own messages" on public.messages for update to authenticated using(sender_id=auth.uid() and public.is_conversation_member(conversation_id)) with check(sender_id=auth.uid() and public.is_conversation_member(conversation_id));
create policy "Reactions visible to members" on public.message_reactions for select to authenticated using(exists(select 1 from public.messages m where m.id=message_id and public.is_conversation_member(m.conversation_id)));
create policy "Members manage own reactions" on public.message_reactions for all to authenticated using(user_id=auth.uid() and exists(select 1 from public.messages m where m.id=message_id and public.is_conversation_member(m.conversation_id))) with check(user_id=auth.uid() and exists(select 1 from public.messages m where m.id=message_id and public.is_conversation_member(m.conversation_id)));
create policy "Members access attachments" on public.attachments for select to authenticated using(public.is_conversation_member(conversation_id));
create policy "Members attach to own sent messages" on public.attachments for insert to authenticated with check(uploader_id=auth.uid() and public.is_conversation_member(conversation_id) and exists(select 1 from public.messages m where m.id=message_id and m.sender_id=auth.uid() and m.conversation_id=conversation_id));
create policy "Members see reads" on public.message_reads for select to authenticated using(exists(select 1 from public.messages m where m.id=message_id and public.is_conversation_member(m.conversation_id)));
create policy "Users set own reads" on public.message_reads for all to authenticated using(user_id=auth.uid() and exists(select 1 from public.messages m where m.id=message_id and public.is_conversation_member(m.conversation_id))) with check(user_id=auth.uid() and exists(select 1 from public.messages m where m.id=message_id and public.is_conversation_member(m.conversation_id)));
create policy "Members see pins" on public.message_pins for select to authenticated using(public.is_conversation_member(conversation_id));
create policy "Members pin messages" on public.message_pins for all to authenticated using(public.is_conversation_member(conversation_id) and (public.is_group_admin(conversation_id) or exists(select 1 from public.conversations c where c.id=conversation_id and c.kind='direct'))) with check(pinned_by=auth.uid() and public.is_conversation_member(conversation_id) and (public.is_group_admin(conversation_id) or exists(select 1 from public.conversations c where c.id=conversation_id and c.kind='direct')));
create policy "Users manage saved messages" on public.saved_messages for all to authenticated using(user_id=auth.uid() and exists(select 1 from public.messages m where m.id=message_id and public.is_conversation_member(m.conversation_id))) with check(user_id=auth.uid() and exists(select 1 from public.messages m where m.id=message_id and public.is_conversation_member(m.conversation_id)));
create policy "Users manage own notifications" on public.notifications for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
create policy "Users manage own blocks" on public.blocks for all to authenticated using(blocker_id=auth.uid()) with check(blocker_id=auth.uid());
create policy "Users manage own settings" on public.user_settings for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('nexus-private','nexus-private',false,26214400,array['image/jpeg','image/png','image/webp','image/gif','video/mp4','audio/mpeg','audio/mp4','audio/webm','application/pdf','text/plain','application/rtf','application/msword','application/vnd.openxmlformats-officedocument.wordprocessingml.document','application/vnd.ms-excel','application/vnd.openxmlformats-officedocument.spreadsheetml.sheet','application/vnd.ms-powerpoint','application/vnd.openxmlformats-officedocument.presentationml.presentation','application/zip','application/octet-stream']) on conflict(id) do nothing;
create policy "Members read conversation files" on storage.objects for select to authenticated using(bucket_id='nexus-private' and public.is_conversation_member(((storage.foldername(name))[1])::uuid));
create policy "Members upload own conversation files" on storage.objects for insert to authenticated with check(bucket_id='nexus-private' and (storage.foldername(name))[2]=auth.uid()::text and public.is_conversation_member(((storage.foldername(name))[1])::uuid));

alter publication supabase_realtime add table public.messages, public.message_reads, public.message_reactions, public.notifications;

-- Create an invitation (repeat for up to five email addresses). Send the generated code privately.
-- insert into public.invitations(email,code_hash,expires_at)
-- values ('member@example.com', encode(extensions.digest('replace-with-random-code','sha256'),'hex'), now()+interval '14 days');

