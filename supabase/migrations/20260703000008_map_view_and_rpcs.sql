-- GeoJSON-friendly view for map rendering + issue-support toggle RPC.

-- Map view: returns location as [lon, lat] so client-side MapLibre can drop it
-- straight into a GeoJSON feature without needing to parse WKB.
create or replace view public.issues_map
with (security_invoker = true)
as
  select
    i.id, i.title, i.severity, i.status, i.support_count, i.locality,
    i.category_id, c.slug as category_slug,
    st_x(i.location::geometry) as lon,
    st_y(i.location::geometry) as lat,
    i.created_at
  from public.issues i
  left join public.issue_categories c on c.id = i.category_id
  where i.status <> 'closed_hidden';

grant select on public.issues_map to anon, authenticated;

-- Toggle support: adds or removes the current user's row idempotently.
-- Returns the resulting support_count.
create or replace function public.toggle_issue_support(p_issue_id uuid)
returns int
language plpgsql security definer as $$
declare
  v_count int;
  v_exists boolean;
begin
  if auth.uid() is null then
    raise exception 'must be signed in';
  end if;

  select exists (
    select 1 from public.issue_supports
     where issue_id = p_issue_id and user_id = auth.uid()
  ) into v_exists;

  if v_exists then
    delete from public.issue_supports
     where issue_id = p_issue_id and user_id = auth.uid();
  else
    insert into public.issue_supports (issue_id, user_id)
      values (p_issue_id, auth.uid())
      on conflict do nothing;
  end if;

  select support_count into v_count from public.issues where id = p_issue_id;
  return v_count;
end $$;

grant execute on function public.toggle_issue_support(uuid) to authenticated;

-- Convenience RPC for officials: assign an issue to a department + official + move to 'assigned'.
create or replace function public.assign_issue(
  p_issue_id uuid,
  p_department_id uuid,
  p_official_id uuid default null
) returns void language plpgsql security definer as $$
begin
  if public.current_role() not in ('official', 'admin') then
    raise exception 'permission denied';
  end if;
  update public.issues
     set assigned_department_id = p_department_id,
         assigned_official_id = p_official_id,
         status = case when status in ('reported', 'under_review') then 'assigned'::public.issue_status else status end
   where id = p_issue_id;
end $$;

grant execute on function public.assign_issue(uuid, uuid, uuid) to authenticated;
