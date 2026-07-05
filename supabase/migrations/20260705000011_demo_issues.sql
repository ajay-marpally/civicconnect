-- Demo issues around Hyderabad for hackathon demo. Idempotent (skips if any issues exist).

do $$
declare
  v_citizen uuid;
  v_official uuid;
begin
  select id into v_citizen from public.profiles where full_name = 'Demo Citizen' limit 1;
  select id into v_official from public.profiles where full_name = 'Demo Official' limit 1;
  if v_citizen is null then return; end if;
  if exists (select 1 from public.issues limit 1) then return; end if;

  insert into public.issues (reporter_id, title, description, category_id, severity, location, locality, status)
  select v_citizen, t.title, t.descr,
         (select id from public.issue_categories where slug = t.cat),
         t.sev,
         st_setsrid(st_makepoint(t.lon, t.lat), 4326)::geography,
         t.loc, t.st::public.issue_status
  from (values
    ('Deep pothole near Ameerpet metro', 'Large pothole causing two-wheeler accidents, exists for 3 weeks.', 'pothole', 5, 78.4483, 17.4375, 'Ameerpet', 'reported'),
    ('Burst water pipeline on road', 'Clean water flooding the street for 2 days, huge wastage.', 'water_leak', 4, 78.4867, 17.4239, 'Begumpet', 'assigned'),
    ('Streetlights dark on full stretch', 'Entire 500m stretch dark at night, unsafe for pedestrians.', 'streetlight', 3, 78.3915, 17.4400, 'Madhapur', 'in_progress'),
    ('Garbage pileup at market corner', 'Not collected for a week, foul smell and stray dogs.', 'garbage', 4, 78.4747, 17.3616, 'Charminar', 'reported'),
    ('Drain overflow near school', 'Drainage overflowing onto the road children use daily.', 'drainage', 5, 78.5562, 17.3457, 'LB Nagar', 'under_review'),
    ('Water logging under flyover', 'Knee-deep water after every rain, traffic blocked.', 'flooding', 4, 78.4983, 17.4062, 'Secunderabad', 'reported'),
    ('Fallen tree blocking footpath', 'Tree fell during last storm, still lying across footpath.', 'tree_fallen', 2, 78.4260, 17.4126, 'Banjara Hills', 'resolved'),
    ('Road caving in near IT park', 'Road surface sinking, likely cavity underneath.', 'road_damage', 5, 78.3809, 17.4483, 'Hitech City', 'assigned'),
    ('No water supply for 4 days', 'Entire colony without municipal water supply.', 'no_water', 4, 78.5247, 17.3841, 'Dilsukhnagar', 'in_progress'),
    ('Open dumping in vacant plot', 'Construction debris and household waste dumped illegally.', 'open_dump', 3, 78.4563, 17.4948, 'Kompally', 'reported'),
    ('Frequent power cuts in evening', 'Daily 2-hour unscheduled power cuts for past week.', 'power_outage', 3, 78.4092, 17.4933, 'Kukatpally', 'under_review'),
    ('Stray cattle on main road', 'Cattle herd blocking traffic during peak hours.', 'stray_animal', 2, 78.5090, 17.4416, 'Tarnaka', 'reported')
  ) as t(title, descr, cat, sev, lon, lat, loc, st);

  -- A few supports from the other demo users
  insert into public.issue_supports (issue_id, user_id)
  select i.id, p.id
  from public.issues i
  cross join public.profiles p
  where p.full_name in ('Demo Admin', 'Demo Moderator', 'Demo Official')
    and i.severity >= 4
  on conflict do nothing;
end $$;
