-- Compteur de réponses : le classement et le suivi des utilisateurs comptaient aussi
-- les textes marqués « lus » dans l'onglet Lecture comme des réponses.
-- L'onglet Quiz, lui, ne les compte pas. Ce script aligne le serveur sur l'app.
-- À lancer UNE fois dans Supabase > SQL Editor > New query > Run (relançable sans risque).

create or replace function public.lb_score(d jsonb, out ok integer, out total integer)
language sql immutable set search_path = public as $$
  select coalesce(sum(case when (v->>'ok') ~ '^\d+$' then (v->>'ok')::int else 0 end), 0)::int,
         coalesce(sum(case when (v->>'ok') ~ '^\d+$' then (v->>'ok')::int else 0 end
                    + case when (v->>'ko') ~ '^\d+$' then (v->>'ko')::int else 0 end), 0)::int
  from jsonb_each(case when jsonb_typeof(d->'stats') = 'object' then d->'stats' else '{}'::jsonb end) as e(k, v)
  where jsonb_typeof(v) = 'object' and left(k, 1) <> 't'
$$;

-- Recalcule tout de suite les scores déjà inscrits
update public.leaderboard l set ok = sc.ok, total = sc.total, updated_at = now()
from public.progress p cross join lateral public.lb_score(p.data) sc
where p.user_id = l.user_id and (l.ok, l.total) is distinct from (sc.ok, sc.total);

-- Vérification
select pseudo, ok, total from public.leaderboard order by ok desc limit 10;
