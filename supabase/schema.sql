-- شغل الملف ده كله مرة واحدة في Supabase > SQL Editor
-- آمن إنك تشغله على مشروع موجود من قبل (بيضيف الجديد بس)

-- =========================================================
-- 1) المستخدمين
-- =========================================================
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text unique not null,
  display_name text not null,
  avatar_url text,
  is_online boolean not null default false,
  last_seen timestamptz not null default now(),
  fcm_token text,
  created_at timestamptz not null default now()
);

alter table public.profiles add column if not exists avatar_url text;
alter table public.profiles add column if not exists is_online boolean not null default false;
alter table public.profiles add column if not exists last_seen timestamptz not null default now();
alter table public.profiles add column if not exists fcm_token text;

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, username, display_name)
  values (
    new.id,
    new.raw_user_meta_data->>'username',
    coalesce(new.raw_user_meta_data->>'display_name', new.raw_user_meta_data->>'username')
  );
  return new;
end; $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

alter table public.profiles enable row level security;
drop policy if exists "profiles readable" on public.profiles;
create policy "profiles readable" on public.profiles
  for select to authenticated using (true);
drop policy if exists "profiles update own" on public.profiles;
create policy "profiles update own" on public.profiles
  for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

-- =========================================================
-- 2) الرسائل الفردية
-- =========================================================
create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  sender_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  receiver_id uuid not null references public.profiles(id) on delete cascade,
  content text,
  type text not null default 'text',
  image_url text,
  media_url text,
  file_name text,
  duration integer,
  latitude double precision,
  longitude double precision,
  created_at timestamptz not null default now(),
  read_at timestamptz,
  delivered_at timestamptz
);

alter table public.messages add column if not exists type text not null default 'text';
alter table public.messages add column if not exists media_url text;
alter table public.messages add column if not exists file_name text;
alter table public.messages add column if not exists duration integer;
alter table public.messages add column if not exists latitude double precision;
alter table public.messages add column if not exists longitude double precision;
alter table public.messages add column if not exists delivered_at timestamptz;

-- شيل الشرط القديم اللي كان بيرفض الصوت والملفات والموقع
alter table public.messages drop constraint if exists messages_check;
do $$ begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'messages_has_content' and conrelid = 'public.messages'::regclass
  ) then
    alter table public.messages add constraint messages_has_content
      check (content is not null or image_url is not null or media_url is not null or type = 'location');
  end if;
end $$;

create index if not exists messages_receiver_idx on public.messages (receiver_id, created_at desc);
create index if not exists messages_sender_idx on public.messages (sender_id, created_at desc);

alter table public.messages enable row level security;
drop policy if exists "read my messages" on public.messages;
create policy "read my messages" on public.messages
  for select to authenticated using (auth.uid() in (sender_id, receiver_id));
drop policy if exists "send as me" on public.messages;
create policy "send as me" on public.messages
  for insert to authenticated with check (sender_id = auth.uid());
drop policy if exists "mark read" on public.messages;
create policy "mark read" on public.messages
  for update to authenticated using (receiver_id = auth.uid());

-- المستلم يقدر يعدل read_at و delivered_at بس
revoke update on public.messages from authenticated;
grant update (read_at, delivered_at) on public.messages to authenticated;

-- =========================================================
-- 3) الجروبات
-- =========================================================
create table if not exists public.groups (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  description text,
  avatar_url text,
  created_by uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.group_members (
  group_id uuid not null references public.groups(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  role text not null default 'member',
  joined_at timestamptz not null default now(),
  primary key (group_id, user_id)
);

create table if not exists public.group_messages (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.groups(id) on delete cascade,
  sender_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  content text,
  type text not null default 'text',
  image_url text,
  media_url text,
  file_name text,
  duration integer,
  latitude double precision,
  longitude double precision,
  created_at timestamptz not null default now()
);

create index if not exists group_messages_group_idx on public.group_messages (group_id, created_at desc);
create index if not exists group_members_user_idx on public.group_members (user_id);

-- دوال مساعدة (security definer عشان نتجنب infinite recursion في الـ RLS)
create or replace function public.is_group_member(gid uuid, uid uuid)
returns boolean language sql security definer stable set search_path = public as $$
  select exists (select 1 from public.group_members where group_id = gid and user_id = uid);
$$;

create or replace function public.is_group_creator(gid uuid, uid uuid)
returns boolean language sql security definer stable set search_path = public as $$
  select exists (select 1 from public.groups where id = gid and created_by = uid);
$$;

grant execute on function public.is_group_member(uuid, uuid) to authenticated;
grant execute on function public.is_group_creator(uuid, uuid) to authenticated;

alter table public.groups enable row level security;
drop policy if exists "groups read members" on public.groups;
create policy "groups read members" on public.groups
  for select to authenticated using (public.is_group_member(id, auth.uid()) or created_by = auth.uid());
drop policy if exists "groups create own" on public.groups;
create policy "groups create own" on public.groups
  for insert to authenticated with check (created_by = auth.uid());
drop policy if exists "groups update creator" on public.groups;
create policy "groups update creator" on public.groups
  for update to authenticated using (created_by = auth.uid());
drop policy if exists "groups delete creator" on public.groups;
create policy "groups delete creator" on public.groups
  for delete to authenticated using (created_by = auth.uid());

alter table public.group_members enable row level security;
drop policy if exists "group members read" on public.group_members;
create policy "group members read" on public.group_members
  for select to authenticated using (public.is_group_member(group_id, auth.uid()));
drop policy if exists "group members add" on public.group_members;
create policy "group members add" on public.group_members
  for insert to authenticated with check (
    public.is_group_creator(group_id, auth.uid()) or public.is_group_member(group_id, auth.uid())
  );
drop policy if exists "group members leave" on public.group_members;
create policy "group members leave" on public.group_members
  for delete to authenticated using (
    user_id = auth.uid() or public.is_group_creator(group_id, auth.uid())
  );

alter table public.group_messages enable row level security;
drop policy if exists "group messages read" on public.group_messages;
create policy "group messages read" on public.group_messages
  for select to authenticated using (public.is_group_member(group_id, auth.uid()));
drop policy if exists "group messages send" on public.group_messages;
create policy "group messages send" on public.group_messages
  for insert to authenticated with check (
    sender_id = auth.uid() and public.is_group_member(group_id, auth.uid())
  );

-- =========================================================
-- 4) تشغيل التحديثات اللحظية (Realtime)
-- =========================================================
do $$ declare t text;
begin
  foreach t in array array['profiles','messages','groups','group_members','group_messages'] loop
    begin
      execute format('alter publication supabase_realtime add table public.%I', t);
    exception when duplicate_object then null;
    end;
  end loop;
end $$;

-- =========================================================
-- 5) التخزين (الصور، الصوت، الفيديو، الملفات، الصور الشخصية)
-- =========================================================
insert into storage.buckets (id, name, public) values
  ('chat-images', 'chat-images', true),
  ('chat-voices', 'chat-voices', true),
  ('chat-files', 'chat-files', true),
  ('chat-videos', 'chat-videos', true),
  ('avatars', 'avatars', true)
on conflict (id) do update set public = true;

drop policy if exists "chat images upload" on storage.objects;
drop policy if exists "chat images read" on storage.objects;
create policy "chat images upload" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'chat-images' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "chat images read" on storage.objects
  for select using (bucket_id = 'chat-images');

do $$ declare b text;
begin
  foreach b in array array['chat-voices','chat-files','chat-videos','avatars'] loop
    execute format('drop policy if exists "%s upload" on storage.objects', b);
    execute format('drop policy if exists "%s read" on storage.objects', b);
    execute format(
      'create policy "%s upload" on storage.objects for insert to authenticated with check (bucket_id = %L and (storage.foldername(name))[1] = auth.uid()::text)',
      b, b
    );
    execute format(
      'create policy "%s read" on storage.objects for select using (bucket_id = %L)',
      b, b
    );
  end loop;
end $$;
