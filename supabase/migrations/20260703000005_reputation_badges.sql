-- Reputation triggers + badge award trigger.
-- Points:
--   +10 when an issue you reported reaches 'resolved'
--   +2 per like received on your discussion or comment
--   +15 when you attend an event as a volunteer (marked attended=true, role='volunteer')

create or replace function public.award_points(target_user uuid, delta int)
returns void language sql security definer as $$
  update public.profiles set reputation_points = reputation_points + delta,
                             updated_at = now()
   where id = target_user;
$$;

-- --- issue resolved -> reporter gets +10, badge check ---
create or replace function public.on_issue_status_resolved()
returns trigger language plpgsql security definer as $$
declare
  v_reporter uuid;
begin
  if new.to_status = 'resolved' and (new.from_status is distinct from 'resolved') then
    select reporter_id into v_reporter from public.issues where id = new.issue_id;
    perform public.award_points(v_reporter, 10);
    perform public.check_badges(v_reporter);
  end if;
  return null;
end $$;

create trigger issue_status_resolved
  after insert on public.issue_status_events
  for each row execute function public.on_issue_status_resolved();

-- --- reaction added -> target author gets +2 ---
create or replace function public.on_reaction_added()
returns trigger language plpgsql security definer as $$
declare
  v_author uuid;
begin
  if new.target_type = 'discussion' then
    select author_id into v_author from public.discussions where id = new.target_id;
  else
    select author_id into v_author from public.discussion_comments where id = new.target_id;
  end if;
  if v_author is not null and v_author <> new.user_id then
    perform public.award_points(v_author, 2);
    perform public.check_badges(v_author);
  end if;
  return null;
end $$;

create trigger reaction_award_points
  after insert on public.discussion_reactions
  for each row execute function public.on_reaction_added();

-- --- volunteer marked attended -> +15 ---
create or replace function public.on_participant_attended()
returns trigger language plpgsql security definer as $$
begin
  if new.attended = true and (old.attended is distinct from true) and new.role = 'volunteer' then
    perform public.award_points(new.user_id, 15);
    perform public.check_badges(new.user_id);
  end if;
  return null;
end $$;

create trigger participant_attended_points
  after update of attended on public.event_participants
  for each row execute function public.on_participant_attended();

-- --- badge check ---
-- Rule: for each badge whose criteria is met and not already awarded, award and notify.
create or replace function public.check_badges(target_user uuid)
returns void language plpgsql security definer as $$
declare
  b record;
  v_count int;
  v_meets boolean;
begin
  for b in select * from public.badges loop
    -- Skip if already awarded.
    if exists (select 1 from public.user_badges where user_id = target_user and badge_id = b.id) then
      continue;
    end if;

    v_meets := false;
    case b.criteria->>'type'
      when 'resolved_reports' then
        select count(*) into v_count
          from public.issues
         where reporter_id = target_user and status = 'resolved';
        v_meets := v_count >= (b.criteria->>'count')::int;
      when 'reputation' then
        select reputation_points into v_count from public.profiles where id = target_user;
        v_meets := v_count >= (b.criteria->>'count')::int;
      when 'volunteer_events' then
        select count(*) into v_count
          from public.event_participants
         where user_id = target_user and role = 'volunteer' and attended = true;
        v_meets := v_count >= (b.criteria->>'count')::int;
      else
        v_meets := false;
    end case;

    if v_meets then
      insert into public.user_badges (user_id, badge_id) values (target_user, b.id);
      insert into public.notifications (user_id, type, payload)
        values (target_user, 'badge_awarded', jsonb_build_object('badge_id', b.id, 'slug', b.slug));
    end if;
  end loop;
end $$;
