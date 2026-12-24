-- A photo may also hold how the player's own character looks and what they were doing: seven digits, and nothing else.
-- The character's name never leaves the player's browser.
create function private.look_of(p jsonb) returns jsonb language sql immutable set search_path = '' as $$
  select case when p->>'c' ~ '^[0-2][0-4][0-8][0-7][0-7][01][0-4]$' then jsonb_build_object('c', p->>'c') else '{}'::jsonb end
$$;
revoke execute on function private.look_of(jsonb) from public, anon, authenticated;

create or replace function public.share_cut(p_me uuid, p_feeling text, p_photos jsonb) returns text language plpgsql security definer set search_path = '' as $$
declare clean jsonb; ok boolean; new_id text;
begin
  if p_me is null or p_photos is null or jsonb_typeof(p_photos) <> 'array' or jsonb_array_length(p_photos) <> 5 or length(p_photos::text) > 2000 then
    raise exception 'bad photos' using errcode = '22023';
  end if;
  -- Rebuild each photo from its six numbers and its look, so nothing else can be stored.
  select jsonb_agg(jsonb_build_object('p', q.p, 's', q.s, 't', q.t, 'x', q.x, 'y', q.y, 'z', q.z) || q.look order by q.i),
         bool_and(q.p between 0 and 5 and q.z between 0 and 2 and q.s between 0 and 2000000000 and q.t between 0 and 100000 and q.x between 0 and 1600 and q.y between 0 and 900)
           and count(*) = count(q.p + q.z + q.s + q.t + q.x + q.y)
    into clean, ok
    from (select i, (e->>'p')::int p, (e->>'s')::bigint s, (e->>'t')::numeric t, (e->>'x')::numeric x, (e->>'y')::numeric y, (e->>'z')::int z, private.look_of(e) look
          from jsonb_array_elements(p_photos) with ordinality v(e, i)) q;
  if ok is not true then raise exception 'bad photos' using errcode = '22023'; end if;
  if (select count(*) from private.cuts where created_at > now() - interval '1 hour') >= 1000 then
    raise exception 'busy' using errcode = 'P0001';
  end if;
  insert into private.cuts (owner, feeling, photos) values (private.who(p_me), p_feeling, clean) returning id into new_id;
  return new_id;
end $$;

create or replace function public.daily_post(p_me uuid, p_photo jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare me text := private.who(p_me); today date := (now() at time zone 'Africa/Lagos')::date; plan record; q record;
begin
  if me is null or p_photo is null or length(p_photo::text) > 400 then raise exception 'bad photo' using errcode = '22023'; end if;
  select * into plan from private.day_plan(today);
  select (p_photo->>'p')::int p, (p_photo->>'s')::bigint s, (p_photo->>'t')::numeric t, (p_photo->>'x')::numeric x, (p_photo->>'y')::numeric y, (p_photo->>'z')::int z into q;
  if (q.p between 0 and 5 and q.z between 0 and 2 and q.s between 0 and 2000000000 and q.t between 0 and 100000 and q.x between 0 and 1600 and q.y between 0 and 900) is not true then
    raise exception 'bad photo' using errcode = '22023';
  end if;
  if q.p = plan.place and q.s = plan.seed and exists (select 1 from private.daily_open where day = today and player = me) then
    if (select count(*) from private.daily where created_at > now() - interval '1 hour') >= 3000 then raise exception 'busy' using errcode = 'P0001'; end if;
    insert into private.daily (day, player, photo) values (today, me, jsonb_build_object('p', q.p, 's', q.s, 't', q.t, 'x', q.x, 'y', q.y, 'z', q.z) || private.look_of(p_photo)) on conflict do nothing;
  end if;
  return private.daily_state(me);
end $$;
