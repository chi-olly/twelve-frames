-- Six outfits, ten heads and six kinds of cloth. Still seven digits and nothing else.
create or replace function private.look_of(p jsonb) returns jsonb language sql immutable set search_path = '' as $$
  select case when p->>'c' ~ '^[0-5][0-4][0-9][0-7][0-7][0-5][0-4]$' then jsonb_build_object('c', p->>'c') else '{}'::jsonb end
$$;
