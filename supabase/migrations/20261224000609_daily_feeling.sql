-- One feeling and one place a day, the same for everyone. A day starts at midnight in Lagos.
-- A player judges two photos before the day's feeling is sent to them, because knowing it would spoil their judging.
create table private.daily (
  id text primary key default substr(replace(gen_random_uuid()::text, '-', ''), 1, 12),
  day date not null,
  player text not null,
  photo jsonb not null,
  created_at timestamptz not null default now(),
  unique (day, player)
);
create index daily_created on private.daily (created_at);

create table private.daily_answers (
  photo text not null references private.daily (id) on delete cascade,
  viewer text not null,
  feeling text not null check (feeling in ('trust','lonely','hope','hungry','joy','calm','worry','pride','work','city','flat')),
  day date not null,
  created_at timestamptz not null default now(),
  primary key (photo, viewer)
);
create index daily_answers_viewer on private.daily_answers (viewer, day);

-- Who has been shown the day's feeling. It stays open for them for the rest of the day.
create table private.daily_open (
  day date not null,
  player text not null,
  primary key (day, player)
);
alter table private.daily enable row level security;
alter table private.daily_answers enable row level security;
alter table private.daily_open enable row level security;

-- Twenty pairs of feeling and place, in turn. Places are numbered as in PLACES in index.html.
create function private.day_plan(p_day date) returns table (feeling text, place int, seed int) language sql immutable set search_path = '' as $$
  select split_part(v, ' ', 1), split_part(v, ' ', 2)::int, 100000 + n * 10
  from (select p_day - date '2026-12-01' as n) d,
  lateral (select (array['hope 2','work 3','lonely 5','joy 1','worry 4','city 0','pride 3','calm 2','trust 4','hungry 1',
    'joy 5','work 1','lonely 0','hope 4','city 1','calm 5','worry 0','trust 3','pride 5','lonely 2'])[n % 20 + 1] as v) p
$$;

create function private.daily_felt(p_photo text) returns jsonb language sql stable set search_path = '' as $$
  select coalesce(jsonb_object_agg(f.feeling, f.n), '{}'::jsonb) from (select feeling, count(*) n from private.daily_answers where photo = p_photo group by feeling) f
$$;

create function private.daily_state(p_who text) returns jsonb language plpgsql set search_path = '' as $$
declare today date := (now() at time zone 'Africa/Lagos')::date; plan record; done int; opened boolean; nxt jsonb; r jsonb;
begin
  select * into plan from private.day_plan(today);
  select count(*) into done from private.daily_answers where viewer = p_who and day = today;
  opened := exists (select 1 from private.daily_open where day = today and player = p_who);
  -- Photos with the fewest answers go first. Someone who knows today's feeling is only given photos from earlier days.
  select jsonb_build_object('id', d.id, 'photo', d.photo) into nxt from private.daily d
    where d.day > today - 7 and d.player <> p_who and (not opened or d.day < today)
      and not exists (select 1 from private.daily_answers a where a.photo = d.id and a.viewer = p_who)
    order by (select count(*) from private.daily_answers a where a.photo = d.id), d.day desc, random() limit 1;
  if not opened and (done >= 2 or nxt is null) then
    delete from private.daily_open where day < today - 1;
    insert into private.daily_open (day, player) values (today, p_who) on conflict do nothing;
    return private.daily_state(p_who);
  end if;
  r := jsonb_build_object('day', today, 'open', opened, 'done', done, 'need', 2, 'next', nxt);
  if not opened then return r; end if;
  return r || jsonb_build_object('feeling', plan.feeling, 'place', plan.place, 'seed', plan.seed,
    'mine', (select coalesce(jsonb_agg(jsonb_build_object('day', d.day, 'photo', d.photo, 'meant', p.feeling, 'felt', private.daily_felt(d.id)) order by d.day desc), '[]'::jsonb)
             from private.daily d, lateral private.day_plan(d.day) p where d.player = p_who and d.day > today - 7),
    'judged', (select coalesce(jsonb_agg(jsonb_build_object('photo', d.photo, 'yours', a.feeling, 'meant', p.feeling, 'felt', private.daily_felt(d.id)) order by a.created_at desc), '[]'::jsonb)
             from private.daily_answers a join private.daily d on d.id = a.photo, lateral private.day_plan(d.day) p where a.viewer = p_who and a.day = today));
end $$;

create function public.daily_home(p_me uuid) returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  if p_me is null then raise exception 'no player' using errcode = '22023'; end if;
  return private.daily_state(private.who(p_me));
end $$;

-- A photo counts only if it's of today's place, by someone who has opened the day. The first one stands.
create function public.daily_post(p_me uuid, p_photo jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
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
    insert into private.daily (day, player, photo) values (today, me, jsonb_build_object('p', q.p, 's', q.s, 't', q.t, 'x', q.x, 'y', q.y, 'z', q.z)) on conflict do nothing;
  end if;
  return private.daily_state(me);
end $$;

create function public.daily_answer(p_me uuid, p_id text, p_feeling text) returns jsonb language plpgsql security definer set search_path = '' as $$
declare me text := private.who(p_me);
begin
  if me is null then raise exception 'no player' using errcode = '22023'; end if;
  insert into private.daily_answers (photo, viewer, feeling, day)
    select id, me, p_feeling, (now() at time zone 'Africa/Lagos')::date from private.daily where id = p_id and player <> me on conflict do nothing;
  return private.daily_state(me);
end $$;

revoke execute on all functions in schema private from public, anon, authenticated;
revoke execute on function public.daily_home(uuid), public.daily_post(uuid, jsonb), public.daily_answer(uuid, text, text) from public;
grant execute on function public.daily_home(uuid), public.daily_post(uuid, jsonb), public.daily_answer(uuid, text, text) to anon, authenticated;
