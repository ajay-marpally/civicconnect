-- Demo accounts for hackathon judging. Idempotent.
-- All passwords: CivicDemo@2026

-- Helper: create a confirmed email/password user if missing.
create or replace function pg_temp.ensure_demo_user(p_email text, p_name text)
returns uuid language plpgsql as $$
declare
  v_id uuid;
begin
  select id into v_id from auth.users where email = p_email;
  if v_id is null then
    v_id := gen_random_uuid();
    insert into auth.users (
      instance_id, id, aud, role, email, encrypted_password,
      email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
      created_at, updated_at, confirmation_token, recovery_token,
      email_change_token_new, email_change
    ) values (
      '00000000-0000-0000-0000-000000000000', v_id, 'authenticated', 'authenticated',
      p_email, extensions.crypt('CivicDemo@2026', extensions.gen_salt('bf')),
      now(), '{"provider":"email","providers":["email"]}',
      jsonb_build_object('full_name', p_name),
      now(), now(), '', '', '', ''
    );
    insert into auth.identities (
      id, user_id, provider_id, identity_data, provider,
      last_sign_in_at, created_at, updated_at
    ) values (
      gen_random_uuid(), v_id, v_id::text,
      jsonb_build_object('sub', v_id::text, 'email', p_email, 'email_verified', true),
      'email', now(), now(), now()
    );
  else
    -- Ensure confirmed + known password for accounts created via signup API
    update auth.users
       set email_confirmed_at = coalesce(email_confirmed_at, now()),
           encrypted_password = extensions.crypt('CivicDemo@2026', extensions.gen_salt('bf'))
     where id = v_id;
  end if;

  insert into public.profiles (id, full_name)
  values (v_id, p_name)
  on conflict (id) do update set full_name = excluded.full_name;

  return v_id;
end $$;

do $$
declare
  v_admin uuid; v_official uuid; v_moderator uuid; v_citizen uuid;
  v_dept uuid;
begin
  v_admin     := pg_temp.ensure_demo_user('admin.civicconnect2026@gmail.com', 'Demo Admin');
  v_official  := pg_temp.ensure_demo_user('official.civicconnect2026@gmail.com', 'Demo Official');
  v_moderator := pg_temp.ensure_demo_user('moderator.civicconnect2026@gmail.com', 'Demo Moderator');
  v_citizen   := pg_temp.ensure_demo_user('citizen.civicconnect2026@gmail.com', 'Demo Citizen');

  select id into v_dept from public.departments where name = 'PWD (Roads)';

  update public.profiles set role = 'admin' where id = v_admin;
  update public.profiles set role = 'official', department_id = v_dept where id = v_official;
  update public.profiles set role = 'moderator' where id = v_moderator;
  update public.profiles set role = 'citizen' where id = v_citizen;
end $$;
