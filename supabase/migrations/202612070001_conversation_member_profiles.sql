-- Give PostgREST a direct relationship for embedding member profiles inside
-- conversations and conversation_members queries.
alter table public.conversation_members
  drop constraint if exists conversation_members_user_id_fkey;

alter table public.conversation_members
  add constraint conversation_members_user_id_fkey
  foreign key (user_id) references public.profiles(id) on delete cascade;

notify pgrst, 'reload schema';

