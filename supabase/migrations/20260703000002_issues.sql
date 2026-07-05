-- Issues: categories + issues + images + status events + supports.

create type public.issue_status as enum (
  'reported', 'under_review', 'assigned', 'in_progress', 'resolved', 'closed', 'closed_hidden'
);

create table public.issue_categories (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  name text not null,
  icon text,
  default_department_id uuid references public.departments(id),
  created_at timestamptz not null default now()
);

create table public.issues (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles(id) on delete restrict,
  is_anonymous boolean not null default false,
  title text not null,
  description text not null,
  category_id uuid references public.issue_categories(id),
  severity smallint not null default 3 check (severity between 1 and 5),
  location geography(Point, 4326) not null,
  locality text,
  status public.issue_status not null default 'reported',
  assigned_department_id uuid references public.departments(id),
  assigned_official_id uuid references public.profiles(id),
  support_count int not null default 0,
  image_embedding vector(768),
  ai_suggested_category_id uuid references public.issue_categories(id),
  ai_confidence real,
  ai_is_civic_issue boolean,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index issues_location_gix on public.issues using gist (location);
create index issues_status_idx on public.issues (status);
create index issues_locality_idx on public.issues (locality);
create index issues_category_idx on public.issues (category_id);
create index issues_assigned_dept_idx on public.issues (assigned_department_id);
create index issues_search_idx on public.issues
  using gin (to_tsvector('english', coalesce(title, '') || ' ' || coalesce(description, '')));
-- IVFFlat vector index (created lazily once data exists; safe to create empty too).
create index issues_embedding_idx on public.issues
  using ivfflat (image_embedding vector_cosine_ops) with (lists = 100);

create table public.issue_images (
  id uuid primary key default gen_random_uuid(),
  issue_id uuid not null references public.issues(id) on delete cascade,
  storage_path text not null,
  uploaded_by uuid not null references public.profiles(id),
  is_resolution_evidence boolean not null default false,
  created_at timestamptz not null default now()
);

create index issue_images_issue_idx on public.issue_images (issue_id);

create table public.issue_status_events (
  id uuid primary key default gen_random_uuid(),
  issue_id uuid not null references public.issues(id) on delete cascade,
  from_status public.issue_status,
  to_status public.issue_status not null,
  changed_by uuid not null references public.profiles(id),
  note text,
  created_at timestamptz not null default now()
);

create index issue_status_events_issue_idx on public.issue_status_events (issue_id, created_at desc);

create table public.issue_supports (
  issue_id uuid not null references public.issues(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (issue_id, user_id)
);

-- Keep support_count in sync.
create or replace function public.bump_support_count()
returns trigger language plpgsql as $$
begin
  if tg_op = 'INSERT' then
    update public.issues set support_count = support_count + 1 where id = new.issue_id;
  elsif tg_op = 'DELETE' then
    update public.issues set support_count = support_count - 1 where id = old.issue_id;
  end if;
  return null;
end $$;

create trigger issue_supports_count
  after insert or delete on public.issue_supports
  for each row execute function public.bump_support_count();

-- Emit a status event whenever issues.status changes.
create or replace function public.log_issue_status_change()
returns trigger language plpgsql as $$
begin
  if new.status <> old.status then
    insert into public.issue_status_events (issue_id, from_status, to_status, changed_by)
    values (new.id, old.status, new.status, auth.uid());
    new.updated_at := now();
  end if;
  return new;
end $$;

create trigger issues_status_change
  before update of status on public.issues
  for each row execute function public.log_issue_status_change();

-- ---------------------------------------------------------------------------
-- Public view that masks anonymous reporters.
-- ---------------------------------------------------------------------------
create or replace view public.issues_view
with (security_invoker = true)
as
  select
    i.id, i.title, i.description, i.category_id, i.severity, i.location, i.locality,
    i.status, i.assigned_department_id, i.assigned_official_id, i.support_count,
    i.ai_suggested_category_id, i.ai_confidence, i.created_at, i.updated_at,
    case when i.is_anonymous then null else i.reporter_id end as reporter_id,
    i.is_anonymous
  from public.issues i;

-- ---------------------------------------------------------------------------
-- RLS
-- ---------------------------------------------------------------------------
alter table public.issue_categories enable row level security;
alter table public.issues enable row level security;
alter table public.issue_images enable row level security;
alter table public.issue_status_events enable row level security;
alter table public.issue_supports enable row level security;

create policy issue_categories_read on public.issue_categories for select using (true);
create policy issue_categories_admin on public.issue_categories for all
  using (public.current_role() = 'admin')
  with check (public.current_role() = 'admin');

-- Issues: public read (except hidden), citizens INSERT own, edit before assignment.
create policy issues_read on public.issues for select
  using (status <> 'closed_hidden' or public.current_role() in ('moderator', 'admin'));

create policy issues_insert_own on public.issues for insert
  with check (auth.uid() = reporter_id);

create policy issues_update_own_early on public.issues for update
  using (
    reporter_id = auth.uid()
    and status = 'reported'
    and assigned_department_id is null
  )
  with check (reporter_id = auth.uid());

create policy issues_update_official on public.issues for update
  using (
    public.current_role() = 'official'
    and assigned_department_id = public.current_department()
  )
  with check (
    public.current_role() = 'official'
    and assigned_department_id = public.current_department()
  );

create policy issues_moderator_hide on public.issues for update
  using (public.current_role() in ('moderator', 'admin'))
  with check (public.current_role() in ('moderator', 'admin'));

create policy issues_delete_own_early on public.issues for delete
  using (reporter_id = auth.uid() and status = 'reported' and assigned_department_id is null);

-- Issue images: readable with the issue, uploader must be the issue reporter OR the assigned official (for resolution evidence).
create policy issue_images_read on public.issue_images for select using (true);
create policy issue_images_insert on public.issue_images for insert
  with check (
    uploaded_by = auth.uid()
    and (
      exists (select 1 from public.issues i where i.id = issue_id and i.reporter_id = auth.uid())
      or (
        public.current_role() = 'official'
        and exists (
          select 1 from public.issues i
          where i.id = issue_id and i.assigned_department_id = public.current_department()
        )
      )
    )
  );

-- Status events: read-all (for lifecycle history), insert only via trigger (no user-facing insert policy).
create policy issue_status_events_read on public.issue_status_events for select using (true);

-- Supports: any citizen can support/unsupport, but only once per pair.
create policy issue_supports_read on public.issue_supports for select using (true);
create policy issue_supports_insert on public.issue_supports for insert
  with check (user_id = auth.uid());
create policy issue_supports_delete on public.issue_supports for delete
  using (user_id = auth.uid());
