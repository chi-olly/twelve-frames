-- A look may end in three more digits: face, age, extra. Older seven-digit looks stay valid.
create or replace function private.look_of(p jsonb) returns jsonb language sql immutable set search_path = '' as $$
  select case when p->>'c' ~ '^[0-5][0-4][0-9][0-7][0-7][0-5][0-4]([0-5][0-2][0-3])?$' then jsonb_build_object('c', p->>'c') else '{}'::jsonb end
$$;
