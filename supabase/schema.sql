-- شغل الملف ده كله مرة واحدة في Supabase > SQL Editor

-- 1) جدول المستخدمين
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text unique not null,
  display_name text not null,
  avatar_url text,
  created_at timestamptz not null default now()
);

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

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

alter table public.profiles enable row level security;
create policy "profiles readable" on public.profiles
  for select to authenticated using (true);
create policy "profiles update own" on public.profiles
  for update to authenticated using (id = auth.uid());

-- 2) الرسائل
create table public.messages (
  id uuid primary key default gen_random_uuid(),
  sender_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  receiver_id uuid not null references public.profiles(id) on delete cascade,
  content text,
  image_url text,
  created_at timestamptz not null default now(),
  read_at timestamptz,
  check (content is not null or image_url is not null)
);
create index messages_receiver_idx on public.messages (receiver_id, created_at desc);
create index messages_sender_idx on public.messages (sender_id, created_at desc);

alter table public.messages enable row level security;
create policy "read my messages" on public.messages
  for select to authenticated using (auth.uid() in (sender_id, receiver_id));
create policy "send as me" on public.messages
  for insert to authenticated with check (sender_id = auth.uid());
create policy "mark read" on public.messages
  for update to authenticated using (receiver_id = auth.uid());

-- المستلم يقدر يعدل read_at بس
revoke update on public.messages from authenticated;
grant update (read_at) on public.messages to authenticated;

-- تشغيل الرسائل اللحظية
alter publication supabase_realtime add table public.messages;

-- 3) تخزين الصور
insert into storage.buckets (id, name, public)
values ('chat-images', 'chat-images', true)
on conflict (id) do nothing;

create policy "chat images upload" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'chat-images' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "chat images read" on storage.objects
  for select using (bucket_id = 'chat-images');
