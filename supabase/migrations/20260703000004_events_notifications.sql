-- Events, event participants, notifications, FCM tokens, civic alerts.

create type public.event_role as enum ('participant', 'volunteer');
create type public.notification_type as enum (
  'issue_status_update', 'issue_new_nearby', 'discussion_reply',
  'event_reminder', 'event_registered', 'civic_alert', 'badge_awarded'
);
create type public.alert_severity as enum ('info', 'warning', 'critical');

create table public.events (
  id uuid primary key default gen_random_uuid(),
  organizer_id uuid not null references public.profiles(id) on delete restrict,
  title text not null,
  description text not null,
  category text,
  location geography(Point, 4326),
  locality text,
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  capacity int,
  cancelled boolean not null default false,
  created_at timestamptz not null default now()
);

create index events_starts_idx on public.events (starts_at);
create index events_locality_idx on public.events (locality);
create index events_location_gix on public.events using gist (location);

create table public.event_participants (
  event_id uuid not null references public.events(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  role public.event_role not null default 'participant',
  attended boolean not null default false,
  registered_at timestamptz not null default now(),
  primary key (event_id, user_id)
);

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  type public.notification_type not null,
  payload jsonb not null default '{}'::jsonb,
  read_at timestamptz,
  created_at timestamptz not null default now()
);

create index notifications_user_created_idx on public.notifications (user_id, created_at desc);
create index notifications_user_unread_idx on public.notifications (user_id) where read_at is null;

create table public.fcm_tokens (
  user_id uuid not null references public.profiles(id) on delete cascade,
  token text not null,
  platform text not null,  -- 'android' | 'ios' | 'web'
  updated_at timestamptz not null default now(),
  primary key (user_id, token)
);

create table public.civic_alerts (
  id uuid primary key default gen_random_uuid(),
  issued_by uuid not null references public.profiles(id) on delete restrict,
  title text not null,
  body text not null,
  severity public.alert_severity not null default 'info',
  target_locality text,
  target_area geography(Polygon, 4326),
  expires_at timestamptz,
  created_at timestamptz not null default now()
);

create index civic_alerts_locality_idx on public.civic_alerts (target_locality);
create index civic_alerts_area_gix on public.civic_alerts using gist (target_area);

-- ---------------------------------------------------------------------------
-- Trigger: issue status change → notify the reporter.
-- ---------------------------------------------------------------------------
create or replace function public.notify_status_change()
returns trigger language plpgsql security definer as $$
declare
  v_reporter uuid;
begin
  select reporter_id into v_reporter from public.issues where id = new.issue_id;
  if v_reporter is not null then
    insert into public.notifications (user_id, type, payload)
    values (
      v_reporter,
      'issue_status_update',
      jsonb_build_object(
        'issue_id', new.issue_id,
        'from', new.from_status,
        'to', new.to_status
      )
    );
  end if;
  return null;
end $$;

create trigger issue_status_notify
  after insert on public.issue_status_events
  for each row execute function public.notify_status_change();

-- ---------------------------------------------------------------------------
-- Trigger: new discussion comment → notify parent author.
-- ---------------------------------------------------------------------------
create or replace function public.notify_discussion_reply()
returns trigger language plpgsql security definer as $$
declare
  v_parent_author uuid;
begin
  if new.parent_comment_id is not null then
    select author_id into v_parent_author
      from public.discussion_comments where id = new.parent_comment_id;
  else
    select author_id into v_parent_author
      from public.discussions where id = new.discussion_id;
  end if;

  if v_parent_author is not null and v_parent_author <> new.author_id then
    insert into public.notifications (user_id, type, payload)
    values (
      v_parent_author,
      'discussion_reply',
      jsonb_build_object(
        'discussion_id', new.discussion_id,
        'comment_id', new.id,
        'author_id', new.author_id
      )
    );
  end if;
  return null;
end $$;

create trigger discussion_reply_notify
  after insert on public.discussion_comments
  for each row execute function public.notify_discussion_reply();

-- ---------------------------------------------------------------------------
-- RLS
-- ---------------------------------------------------------------------------
alter table public.events enable row level security;
alter table public.event_participants enable row level security;
alter table public.notifications enable row level security;
alter table public.fcm_tokens enable row level security;
alter table public.civic_alerts enable row level security;

create policy events_read on public.events for select using (true);
create policy events_insert on public.events for insert
  with check (public.current_role() in ('official', 'moderator', 'admin') and organizer_id = auth.uid());
create policy events_update_own on public.events for update
  using (organizer_id = auth.uid() or public.current_role() = 'admin')
  with check (organizer_id = auth.uid() or public.current_role() = 'admin');

create policy event_participants_read on public.event_participants for select using (true);
create policy event_participants_insert on public.event_participants for insert
  with check (user_id = auth.uid());
create policy event_participants_delete on public.event_participants for delete
  using (user_id = auth.uid());
create policy event_participants_mark_attended on public.event_participants for update
  using (
    exists (select 1 from public.events e where e.id = event_id and e.organizer_id = auth.uid())
    or public.current_role() = 'admin'
  );

create policy notifications_read_own on public.notifications for select
  using (user_id = auth.uid());
create policy notifications_update_own on public.notifications for update
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

create policy fcm_tokens_own on public.fcm_tokens for all
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

create policy civic_alerts_read on public.civic_alerts for select using (true);
create policy civic_alerts_write on public.civic_alerts for all
  using (public.current_role() in ('official', 'admin'))
  with check (public.current_role() in ('official', 'admin'));
