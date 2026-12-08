-- Classement de l'app de japonais : à lancer UNE fois dans Supabase > SQL Editor > New query > Run.
-- Les scores sont calculés par le serveur à partir de la table progress. Chacun ne peut changer que son pseudo.

create table if not exists public.leaderboard (
  user_id uuid primary key default auth.uid() references auth.users(id) on delete cascade,
  pseudo text not null check (char_length(pseudo) between 2 and 20),
  ok integer not null default 0,
  total integer not null default 0,
  updated_at timestamptz not null default now()
);
create unique index if not exists leaderboard_pseudo_unique on public.leaderboard (lower(pseudo));

alter table public.leaderboard enable row level security;
drop policy if exists "classement lisible" on public.leaderboard;
drop policy if exists "je m'inscris" on public.leaderboard;
drop policy if exists "je change mon pseudo" on public.leaderboard;
drop policy if exists "je me retire" on public.leaderboard;
create policy "classement lisible" on public.leaderboard for select to authenticated using (true);
create policy "je m'inscris" on public.leaderboard for insert to authenticated with check (auth.uid() = user_id);
create policy "je change mon pseudo" on public.leaderboard for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "je me retire" on public.leaderboard for delete to authenticated using (auth.uid() = user_id);

revoke all on public.leaderboard from anon, authenticated;
grant select, delete on public.leaderboard to authenticated;
grant insert (user_id, pseudo) on public.leaderboard to authenticated;
grant update (pseudo) on public.leaderboard to authenticated;

-- score = somme des bonnes réponses / somme des réponses, dans data.stats
create or replace function public.lb_score(d jsonb, out ok integer, out total integer)
language sql immutable set search_path = public as $$
  select coalesce(sum(case when (v->>'ok') ~ '^\d+$' then (v->>'ok')::int else 0 end), 0)::int,
         coalesce(sum(case when (v->>'ok') ~ '^\d+$' then (v->>'ok')::int else 0 end
                    + case when (v->>'ko') ~ '^\d+$' then (v->>'ko')::int else 0 end), 0)::int
  from jsonb_each(case when jsonb_typeof(d->'stats') = 'object' then d->'stats' else '{}'::jsonb end) as e(k, v)
  where jsonb_typeof(v) = 'object'
$$;

-- à l'inscription : score calculé tout de suite, pseudo nettoyé
create or replace function public.lb_on_join() returns trigger
language plpgsql security definer set search_path = public as $$
declare s record;
begin
  new.pseudo := btrim(regexp_replace(new.pseudo, '\s+', ' ', 'g'));
  select sc.ok, sc.total into s from public.progress p cross join lateral public.lb_score(p.data) sc where p.user_id = new.user_id;
  new.ok := coalesce(s.ok, 0); new.total := coalesce(s.total, 0); new.updated_at := now();
  return new;
end $$;
drop trigger if exists lb_join on public.leaderboard;
create trigger lb_join before insert on public.leaderboard for each row execute function public.lb_on_join();

-- à chaque synchro de progression : score mis à jour
create or replace function public.lb_from_progress() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  update public.leaderboard l set ok = sc.ok, total = sc.total, updated_at = now()
  from public.lb_score(new.data) sc
  where l.user_id = new.user_id and (l.ok, l.total) is distinct from (sc.ok, sc.total);
  return new;
end $$;
drop trigger if exists lb_progress on public.progress;
create trigger lb_progress after insert or update on public.progress for each row execute function public.lb_from_progress();

-- temps réel
do $$ begin
  alter publication supabase_realtime add table public.leaderboard;
exception when duplicate_object then null; end $$;
