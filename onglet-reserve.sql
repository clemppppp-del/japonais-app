-- Onglet « Bientôt » réservé : à lancer UNE fois dans Supabase > SQL Editor > New query > Run.
-- Chacun peut seulement vérifier s'il est lui-même dans la liste ; personne ne peut s'y ajouter depuis l'app.

create table if not exists public.admins (
  user_id uuid primary key references auth.users(id) on delete cascade
);
alter table public.admins enable row level security;
drop policy if exists "je vois si je suis admin" on public.admins;
create policy "je vois si je suis admin" on public.admins for select to authenticated using (auth.uid() = user_id);
revoke all on public.admins from anon, authenticated;
grant select on public.admins to authenticated;

-- Ajoute le tout premier compte créé dans l'app (le tien).
insert into public.admins (user_id)
select id from auth.users order by created_at limit 1
on conflict do nothing;

-- Vérification : l'e-mail affiché en bas doit être le tien.
select u.email as admin from public.admins a join auth.users u on u.id = a.user_id;
