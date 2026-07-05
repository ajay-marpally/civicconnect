-- Community: discussions, comments (threaded), reactions (like/upvote), attached images.

create table public.discussions (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references public.profiles(id) on delete cascade,
  locality text,
  title text not null,
  body text not null,
  hidden boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index discussions_locality_idx on public.discussions (locality);
create index discussions_author_idx on public.discussions (author_id);
create index discussions_created_idx on public.discussions (created_at desc);

create table public.discussion_comments (
  id uuid primary key default gen_random_uuid(),
  discussion_id uuid not null references public.discussions(id) on delete cascade,
  parent_comment_id uuid references public.discussion_comments(id) on delete cascade,
  author_id uuid not null references public.profiles(id) on delete cascade,
  body text not null,
  hidden boolean not null default false,
  created_at timestamptz not null default now()
);

create index discussion_comments_discussion_idx on public.discussion_comments (discussion_id);
create index discussion_comments_parent_idx on public.discussion_comments (parent_comment_id);

create table public.discussion_images (
  id uuid primary key default gen_random_uuid(),
  discussion_id uuid references public.discussions(id) on delete cascade,
  comment_id uuid references public.discussion_comments(id) on delete cascade,
  storage_path text not null,
  uploaded_by uuid not null references public.profiles(id),
  created_at timestamptz not null default now(),
  check ((discussion_id is not null) <> (comment_id is not null))
);

-- Polymorphic reactions ("like") on discussions OR comments.
create type public.reaction_target as enum ('discussion', 'comment');
create type public.reaction_kind as enum ('like');

create table public.discussion_reactions (
  target_type public.reaction_target not null,
  target_id uuid not null,
  user_id uuid not null references public.profiles(id) on delete cascade,
  reaction public.reaction_kind not null default 'like',
  created_at timestamptz not null default now(),
  primary key (target_type, target_id, user_id, reaction)
);

create index discussion_reactions_target_idx on public.discussion_reactions (target_type, target_id);

-- ---------------------------------------------------------------------------
-- RLS
-- ---------------------------------------------------------------------------
alter table public.discussions enable row level security;
alter table public.discussion_comments enable row level security;
alter table public.discussion_images enable row level security;
alter table public.discussion_reactions enable row level security;

create policy discussions_read on public.discussions for select
  using (not hidden or public.current_role() in ('moderator', 'admin'));
create policy discussions_insert on public.discussions for insert
  with check (auth.uid() = author_id);
create policy discussions_update_own on public.discussions for update
  using (author_id = auth.uid())
  with check (author_id = auth.uid());
create policy discussions_moderate on public.discussions for update
  using (public.current_role() in ('moderator', 'admin'))
  with check (public.current_role() in ('moderator', 'admin'));
create policy discussions_delete_moderate on public.discussions for delete
  using (public.current_role() in ('moderator', 'admin'));

create policy comments_read on public.discussion_comments for select
  using (not hidden or public.current_role() in ('moderator', 'admin'));
create policy comments_insert on public.discussion_comments for insert
  with check (auth.uid() = author_id);
create policy comments_update_own on public.discussion_comments for update
  using (author_id = auth.uid())
  with check (author_id = auth.uid());
create policy comments_moderate on public.discussion_comments for update
  using (public.current_role() in ('moderator', 'admin'))
  with check (public.current_role() in ('moderator', 'admin'));
create policy comments_delete_moderate on public.discussion_comments for delete
  using (public.current_role() in ('moderator', 'admin'));

create policy discussion_images_read on public.discussion_images for select using (true);
create policy discussion_images_insert on public.discussion_images for insert
  with check (uploaded_by = auth.uid());

create policy reactions_read on public.discussion_reactions for select using (true);
create policy reactions_insert on public.discussion_reactions for insert
  with check (user_id = auth.uid());
create policy reactions_delete on public.discussion_reactions for delete
  using (user_id = auth.uid());
