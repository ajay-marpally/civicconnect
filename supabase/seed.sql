-- Bootstrap data for a pilot: departments, issue categories, badges.
-- Idempotent: uses ON CONFLICT DO NOTHING everywhere.

-- Departments
insert into public.departments (id, name, contact_email, jurisdiction_locality) values
  (gen_random_uuid(), 'PWD (Roads)', 'pwd@municipality.gov.in', null),
  (gen_random_uuid(), 'Water Supply', 'water@municipality.gov.in', null),
  (gen_random_uuid(), 'Sanitation', 'sanitation@municipality.gov.in', null),
  (gen_random_uuid(), 'Electricity', 'electricity@municipality.gov.in', null),
  (gen_random_uuid(), 'Drainage', 'drainage@municipality.gov.in', null),
  (gen_random_uuid(), 'Parks & Environment', 'parks@municipality.gov.in', null)
on conflict (name) do nothing;

-- Issue categories, each linked to a default department
insert into public.issue_categories (slug, name, icon, default_department_id)
select v.slug, v.name, v.icon, d.id
from (values
  ('pothole',       'Pothole',              'road',        'PWD (Roads)'),
  ('road_damage',   'Road damage',          'construction','PWD (Roads)'),
  ('water_leak',    'Water leak / burst',   'water_drop',  'Water Supply'),
  ('no_water',      'No water supply',      'water_off',   'Water Supply'),
  ('streetlight',   'Broken streetlight',   'lightbulb',   'Electricity'),
  ('power_outage',  'Power outage',         'power_off',   'Electricity'),
  ('garbage',       'Garbage accumulation', 'delete',      'Sanitation'),
  ('open_dump',     'Open dumping',         'delete_forever','Sanitation'),
  ('drainage',      'Drainage blockage',    'water',       'Drainage'),
  ('flooding',      'Water logging',        'flood',       'Drainage'),
  ('tree_fallen',   'Fallen tree',          'park',        'Parks & Environment'),
  ('stray_animal',  'Stray animal',         'pets',        'Sanitation'),
  ('other',         'Other civic concern',  'help_outline', null)
) as v(slug, name, icon, dept_name)
left join public.departments d on d.name = v.dept_name
on conflict (slug) do nothing;

-- Badges
insert into public.badges (slug, name, description, icon, criteria) values
  ('civic_watchdog',  'Civic Watchdog',  'Reported 10 issues that got resolved.',       'shield',    '{"type":"resolved_reports","count":10}'),
  ('local_hero',      'Local Hero',      'Reported 50 issues that got resolved.',       'workspace_premium', '{"type":"resolved_reports","count":50}'),
  ('voice_of_community','Voice of the Community','Earned 100 reputation points.',      'record_voice_over', '{"type":"reputation","count":100}'),
  ('green_champion',  'Green Champion',  'Volunteered at 5 events.',                    'eco',       '{"type":"volunteer_events","count":5}'),
  ('community_pillar','Community Pillar','Earned 500 reputation points.',               'diamond',   '{"type":"reputation","count":500}')
on conflict (slug) do nothing;
