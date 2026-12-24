-- People judge a cut of five photos. The tables sit in a private schema and are reached only through the three functions below.
-- A photo is stored as the numbers that redraw it, never as an image.
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create table private.cuts (
  id text primary key default substr(replace(gen_random_uuid()::text, '-', ''), 1, 12),
  owner text not null,
  feeling text not null check (feeling in ('trust','lonely','hope','hungry','joy','calm','worry','pride','work','city')),
  photos jsonb not null,
  created_at timestamptz not null default now()
);
create index cuts_created on private.cuts (created_at);

create table private.answers (
  cut text not null references private.cuts (id) on delete cascade,
  viewer text not null,
  feeling text not null check (feeling in ('trust','lonely','hope','hungry','joy','calm','worry','pride','work','city','flat')),
  best smallint check (best between 0 and 4),
  created_at timestamptz not null default now(),
  primary key (cut, viewer)
);
alter table private.cuts enable row level security;
alter table private.answers enable row level security;

-- Browsers send a random id. Only its hash is kept, and it is never sent back out.
create function private.who(p uuid) returns text language sql immutable strict set search_path = ''
as $$ select encode(sha256(convert_to(p::text, 'utf8')), 'hex') $$;

-- What this viewer may see. The intent and the answers stay hidden until they have answered, unless the cut is theirs.
create function private.look(p_id text, p_who text) returns jsonb language plpgsql stable set search_path = '' as $$
declare c private.cuts; a private.answers; mine boolean;
begin
  select * into c from private.cuts where id = p_id;
  if not found then return null; end if;
  mine := c.owner = p_who;
  select * into a from private.answers where cut = p_id and viewer = p_who;
  if not mine and a.cut is null then
    return jsonb_build_object('id', c.id, 'photos', c.photos, 'mine', false, 'open', false);
  end if;
  return jsonb_build_object('id', c.id, 'photos', c.photos, 'mine', mine, 'open', true, 'meant', c.feeling, 'yours', a.feeling,
    'felt', coalesce((select jsonb_object_agg(f.feeling, f.n) from (select feeling, count(*) n from private.answers where cut = p_id group by feeling) f), '{}'::jsonb),
    'best', (select jsonb_agg((select count(*) from private.answers x where x.cut = p_id and x.best = i) order by i) from generate_series(0, 4) i));
end $$;

create function public.share_cut(p_me uuid, p_feeling text, p_photos jsonb) returns text language plpgsql security definer set search_path = '' as $$
declare clean jsonb; ok boolean; new_id text;
begin
  if p_me is null or p_photos is null or jsonb_typeof(p_photos) <> 'array' or jsonb_array_length(p_photos) <> 5 or length(p_photos::text) > 2000 then
    raise exception 'bad photos' using errcode = '22023';
  end if;
  -- Rebuild each photo from its six numbers, so nothing else can be stored.
  select jsonb_agg(jsonb_build_object('p', q.p, 's', q.s, 't', q.t, 'x', q.x, 'y', q.y, 'z', q.z) order by q.i),
         bool_and(q.p between 0 and 5 and q.z between 0 and 2 and q.s between 0 and 2000000000 and q.t between 0 and 100000 and q.x between 0 and 1600 and q.y between 0 and 900)
           and count(*) = count(q.p + q.z + q.s + q.t + q.x + q.y)
    into clean, ok
    from (select i, (e->>'p')::int p, (e->>'s')::bigint s, (e->>'t')::numeric t, (e->>'x')::numeric x, (e->>'y')::numeric y, (e->>'z')::int z
          from jsonb_array_elements(p_photos) with ordinality v(e, i)) q;
  if ok is not true then raise exception 'bad photos' using errcode = '22023'; end if;
  if (select count(*) from private.cuts where created_at > now() - interval '1 hour') >= 1000 then
    raise exception 'busy' using errcode = 'P0001';
  end if;
  insert into private.cuts (owner, feeling, photos) values (private.who(p_me), p_feeling, clean) returning id into new_id;
  return new_id;
end $$;

create function public.open_cut(p_me uuid, p_id text) returns jsonb language sql stable security definer set search_path = ''
as $$ select private.look(p_id, private.who(p_me)) $$;

-- The first answer stands: once someone has seen the intent they can't change it.
create function public.judge_cut(p_me uuid, p_id text, p_feeling text, p_best int default null) returns jsonb language plpgsql security definer set search_path = '' as $$
declare me text := private.who(p_me); own text;
begin
  if me is null then raise exception 'no viewer' using errcode = '22023'; end if;
  select owner into own from private.cuts where id = p_id;
  if not found then return null; end if;
  if own <> me and (select count(*) from private.answers where cut = p_id) < 2000 then
    insert into private.answers (cut, viewer, feeling, best) values (p_id, me, p_feeling, p_best) on conflict do nothing;
  end if;
  return private.look(p_id, me);
end $$;

revoke execute on all functions in schema private from public, anon, authenticated;
revoke execute on function public.share_cut(uuid, text, jsonb), public.open_cut(uuid, text), public.judge_cut(uuid, text, text, int) from public;
grant execute on function public.share_cut(uuid, text, jsonb), public.open_cut(uuid, text), public.judge_cut(uuid, text, text, int) to anon, authenticated;
