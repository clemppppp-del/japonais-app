-- Onglet « Bientôt » : interrupteur pour l'ouvrir à tout le monde.
-- À lancer UNE fois dans Supabase > SQL Editor > New query > Run (après onglet-reserve.sql).
-- Tout le monde peut lire l'interrupteur ; seuls les comptes de la table admins peuvent le changer.

create table if not exists public.app_settings (
  key text primary key,
  value jsonb not null default 'false'::jsonb
);
alter table public.app_settings enable row level security;
drop policy if exists "tout le monde lit les réglages" on public.app_settings;
create policy "tout le monde lit les réglages" on public.app_settings for select to anon, authenticated using (true);
drop policy if exists "les admins changent les réglages" on public.app_settings;
create policy "les admins changent les réglages" on public.app_settings for update to authenticated
  using (exists (select 1 from public.admins a where a.user_id = auth.uid()))
  with check (exists (select 1 from public.admins a where a.user_id = auth.uid()));
revoke all on public.app_settings from anon, authenticated;
grant select on public.app_settings to anon, authenticated;
grant update (value) on public.app_settings to authenticated;

-- Fermé au départ : toi seul vois le contenu.
insert into public.app_settings (key, value) values ('bientot_ouvert', 'false'::jsonb), ('accueil_ouvert', 'false'::jsonb), ('menu_ouvert', 'false'::jsonb)
on conflict (key) do nothing;

-- Vérification : doit afficher bientot_ouvert | false
select key, value from public.app_settings;

-- Suivi des utilisateurs : seuls les comptes de la table admins peuvent l'appeler.
create or replace function public.admin_users()
returns table (email text, pseudo text, inscrit timestamptz, derniere_connexion timestamptz, derniere_synchro timestamptz,
               ok integer, total integer, kanji integer, controles jsonb)
language plpgsql stable security definer set search_path = public, auth as $$
begin
  if not exists (select 1 from public.admins a where a.user_id = auth.uid()) then
    raise exception 'réservé' using errcode = '42501';
  end if;
  return query
  select u.email::text, l.pseudo, u.created_at, u.last_sign_in_at, p.updated_at,
         coalesce(sc.ok, 0), coalesce(sc.total, 0),
         (select count(*)::int from jsonb_object_keys(case when jsonb_typeof(p.data->'stats') = 'object' then p.data->'stats' else '{}'::jsonb end) k where k like 'srs:r:%'),
         (select coalesce(jsonb_object_agg(k, v), '{}'::jsonb) from jsonb_each(case when jsonb_typeof(p.data->'best') = 'object' then p.data->'best' else '{}'::jsonb end) b(k, v) where k like 'x%')
  from auth.users u
  left join public.progress p on p.user_id = u.id
  left join public.leaderboard l on l.user_id = u.id
  left join lateral public.lb_score(p.data) sc on true
  order by coalesce(p.updated_at, u.last_sign_in_at, u.created_at) desc nulls last;
end $$;
revoke all on function public.admin_users() from public, anon;
grant execute on function public.admin_users() to authenticated;
