-- Page d'accueil et nouveau menu : interrupteurs pour la montrer à tout le monde.
-- À lancer UNE fois dans Supabase > SQL Editor > New query > Run. On peut le relancer sans risque.
-- Au départ, seuls les comptes de la table admins voient l'accueil et le nouveau menu.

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

-- Fermés au départ (ne change rien s'ils existent déjà).
insert into public.app_settings (key, value) values ('accueil_ouvert', 'false'::jsonb), ('menu_ouvert', 'false'::jsonb), ('bientot_ouvert', 'false'::jsonb)
on conflict (key) do nothing;

-- Vérification : doit afficher accueil_ouvert | false (et bientot_ouvert)
select key, value from public.app_settings;
