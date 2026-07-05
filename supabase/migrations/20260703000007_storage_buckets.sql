-- Storage buckets + policies.
-- Bucket `issues` holds citizen-uploaded issue photos and official resolution evidence.
-- Bucket `avatars` holds profile pictures.
-- Bucket `discussions` holds discussion-attached images.

insert into storage.buckets (id, name, public)
  values ('issues', 'issues', true),
         ('avatars', 'avatars', true),
         ('discussions', 'discussions', true)
on conflict (id) do nothing;

-- Anyone can read (public bucket + civic-transparency mandate).
create policy "public read issues" on storage.objects for select
  using (bucket_id = 'issues');
create policy "public read avatars" on storage.objects for select
  using (bucket_id = 'avatars');
create policy "public read discussions" on storage.objects for select
  using (bucket_id = 'discussions');

-- Authenticated users upload to their own folder (prefix `${auth.uid()}/`).
create policy "authed upload issues" on storage.objects for insert
  with check (
    bucket_id = 'issues'
    and auth.role() = 'authenticated'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

create policy "authed upload avatars" on storage.objects for insert
  with check (
    bucket_id = 'avatars'
    and auth.role() = 'authenticated'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

create policy "authed upload discussions" on storage.objects for insert
  with check (
    bucket_id = 'discussions'
    and auth.role() = 'authenticated'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

-- Only owner can delete their own uploads (or admin).
create policy "owner delete own" on storage.objects for delete
  using (
    bucket_id in ('issues', 'avatars', 'discussions')
    and (
      (storage.foldername(name))[1] = auth.uid()::text
      or public.current_role() = 'admin'
    )
  );
