-- Warchati 13.1 : centre de contrôle du propriétaire
-- journal des actions, encaissements, date de fin exacte, archivage / suppression d'atelier, note privée

alter table public.ateliers
  add column if not exists archive_le timestamptz,
  add column if not exists note_proprio text;

-- Journal du propriétaire : gardé même après suppression d'un atelier (pas de clé étrangère)
create table if not exists public.plateforme_journal (
  id bigint generated always as identity primary key,
  atelier_id uuid,
  atelier_nom text,
  action text not null,
  details text,
  montant numeric(12,2),
  user_id uuid default auth.uid(),
  created_at timestamptz not null default now()
);
create index if not exists plateforme_journal_idx on public.plateforme_journal(atelier_id, created_at desc);
alter table public.plateforme_journal enable row level security;

-- Encaissements de la plateforme (BaridiMob validé ou paiement saisi à la main)
create table if not exists public.plateforme_paiements (
  id uuid primary key default gen_random_uuid(),
  atelier_id uuid,
  atelier_nom text not null,
  montant numeric(12,2) not null check (montant >= 0),
  mode text not null default 'baridimob' check (mode in ('baridimob','especes','virement','autre')),
  duree_mois int not null default 0 check (duree_mois between 0 and 60),
  note text,
  demande_id uuid unique,
  user_id uuid default auth.uid(),
  created_at timestamptz not null default now()
);
create index if not exists plateforme_paiements_idx on public.plateforme_paiements(created_at desc);
alter table public.plateforme_paiements enable row level security;

-- reprise des demandes déjà validées
insert into public.plateforme_paiements(atelier_id, atelier_nom, montant, mode, duree_mois, demande_id, created_at)
  select d.atelier_id, a.nom, d.montant, 'baridimob', p.duree_mois, d.id, coalesce(d.traitee_le, d.created_at)
  from public.demandes_abonnement d join public.ateliers a on a.id = d.atelier_id join public.packs p on p.id = d.pack_id
  where d.statut = 'validee'
on conflict (demande_id) do nothing;

-- ------------------------------------------------------------ outils internes
create or replace function public._proprio_verifier() returns void
language plpgsql stable security definer set search_path = '' as $$
begin
  if not public.est_proprietaire() then raise exception 'Réservé au propriétaire de la plateforme'; end if;
end $$;

create or replace function public._proprio_log(p_atelier uuid, p_action text, p_details text default null, p_montant numeric default null) returns void
language sql security definer set search_path = '' as $$
  insert into public.plateforme_journal(atelier_id, atelier_nom, action, details, montant)
  values (p_atelier, (select nom from public.ateliers where id = p_atelier), p_action, p_details, p_montant)
$$;

create or replace function public._abo_txt(p_abo text, p_fin date) returns text
language sql immutable set search_path = '' as $$
  select p_abo || case when p_fin is null then '' else ' → ' || to_char(p_fin, 'DD/MM/YYYY') end
$$;

revoke execute on function public._proprio_verifier(), public._proprio_log(uuid, text, text, numeric), public._abo_txt(text, date) from anon, authenticated, public;

-- ------------------------------------------------------------ liste des ateliers (enrichie)
drop function if exists public.proprio_ateliers();
create function public.proprio_ateliers()
returns table (id uuid, nom text, code text, telephone text, whatsapp text, email text, adresse text,
               abonnement text, abonnement_fin date, suspendu boolean, archive_le timestamptz, note text,
               membres bigint, max_employes int, vitrine boolean, derniere_activite timestamptz, created_at timestamptz,
               encaisse numeric, demandes_attente bigint)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform public._proprio_verifier();
  return query
    select a.id, a.nom, a.code, a.telephone, a.whatsapp,
           coalesce(a.email, (select u.email::text from auth.users u where u.id = a.id)), a.adresse,
           a.abonnement, a.abonnement_fin, a.suspendu, a.archive_le, a.note_proprio,
           (select count(*) from public.atelier_membres m where m.atelier_id = a.id), a.max_employes, a.vitrine_autorisee,
           (select max(j.created_at) from public.journal_actions j where j.atelier_id = a.id), a.created_at,
           coalesce((select sum(p.montant) from public.plateforme_paiements p where p.atelier_id = a.id), 0),
           (select count(*) from public.demandes_abonnement d where d.atelier_id = a.id and d.statut = 'attente')
    from public.ateliers a order by a.created_at;
end $$;

-- ------------------------------------------------------------ abonnement
-- Date de fin exacte (avancer ou reculer) et type d'abonnement
create or replace function public.proprio_definir_abonnement(p_atelier uuid, p_abonnement text, p_fin date) returns void
language plpgsql security definer set search_path = '' as $$
declare avant text;
begin
  perform public._proprio_verifier();
  if p_abonnement not in ('essai','mensuel','annuel','illimite') then raise exception 'Type d''abonnement inconnu'; end if;
  if p_abonnement <> 'illimite' and p_fin is null then raise exception 'Choisissez une date de fin'; end if;
  select public._abo_txt(abonnement, abonnement_fin) into avant from public.ateliers where id = p_atelier;
  if not found then raise exception 'Atelier introuvable'; end if;
  update public.ateliers set abonnement = p_abonnement, abonnement_fin = case when p_abonnement = 'illimite' then null else p_fin end
  where id = p_atelier;
  perform public._proprio_log(p_atelier, 'abonnement', avant || '  ⇒  ' || public._abo_txt(p_abonnement, case when p_abonnement = 'illimite' then null else p_fin end));
end $$;

create or replace function public.proprio_prolonger(p_atelier uuid, p_mois int, p_abonnement text default null) returns date
language plpgsql security definer set search_path = '' as $$
declare v date; avant text;
begin
  perform public._proprio_verifier();
  select public._abo_txt(abonnement, abonnement_fin) into avant from public.ateliers where id = p_atelier;
  update public.ateliers set
    abonnement = coalesce(p_abonnement, case when abonnement in ('essai','illimite') then 'mensuel' else abonnement end),
    abonnement_fin = greatest(coalesce(abonnement_fin, current_date), current_date) + make_interval(months => p_mois)
  where id = p_atelier returning abonnement_fin into v;
  perform public._proprio_log(p_atelier, 'abonnement', avant || '  ⇒  +' || p_mois || ' mois');
  return v;
end $$;

create or replace function public.proprio_illimite(p_atelier uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform public.proprio_definir_abonnement(p_atelier, 'illimite', null);
end $$;

create or replace function public.proprio_suspendre(p_atelier uuid, p_suspendu boolean) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform public._proprio_verifier();
  update public.ateliers set suspendu = p_suspendu where id = p_atelier and archive_le is null;
  if not found then raise exception 'Atelier introuvable ou archivé'; end if;
  perform public._proprio_log(p_atelier, case when p_suspendu then 'suspension' else 'reactivation' end);
end $$;

create or replace function public.proprio_max_employes(p_atelier uuid, p_max int) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform public._proprio_verifier();
  update public.ateliers set max_employes = p_max where id = p_atelier;
  perform public._proprio_log(p_atelier, 'employes', coalesce(p_max::text, 'illimité'));
end $$;

create or replace function public.proprio_note(p_atelier uuid, p_note text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform public._proprio_verifier();
  update public.ateliers set note_proprio = nullif(trim(p_note), '') where id = p_atelier;
end $$;

-- ------------------------------------------------------------ archivage et suppression
-- Archiver = l'atelier est bloqué (lecture seule) et rangé ; restaurable à tout moment
create or replace function public.proprio_archiver(p_atelier uuid, p_archiver boolean) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform public._proprio_verifier();
  update public.ateliers set archive_le = case when p_archiver then now() end, suspendu = p_archiver where id = p_atelier;
  if not found then raise exception 'Atelier introuvable'; end if;
  perform public._proprio_log(p_atelier, case when p_archiver then 'archivage' else 'restauration' end);
end $$;

-- Suppression définitive : uniquement un atelier archivé, avec son nom exact en confirmation
create or replace function public.proprio_supprimer_atelier(p_atelier uuid, p_confirmation text) returns void
language plpgsql security definer set search_path = '' as $$
declare a public.ateliers;
begin
  perform public._proprio_verifier();
  select * into a from public.ateliers where id = p_atelier for update;
  if not found then raise exception 'Atelier introuvable'; end if;
  if a.archive_le is null then raise exception 'Archivez d''abord l''atelier avant de le supprimer'; end if;
  if trim(coalesce(p_confirmation, '')) <> trim(a.nom) then raise exception 'Le nom saisi ne correspond pas : suppression annulée'; end if;
  insert into public.plateforme_journal(atelier_id, atelier_nom, action, details)
    values (a.id, a.nom, 'suppression', 'Code ' || coalesce(a.code, '—') || ' · ' || public._abo_txt(a.abonnement, a.abonnement_fin));
  delete from public.ateliers where id = p_atelier;
end $$;

-- ------------------------------------------------------------ encaissements
create or replace function public.proprio_paiement_manuel(p_atelier uuid, p_montant numeric, p_mois int, p_mode text, p_note text) returns date
language plpgsql security definer set search_path = '' as $$
declare v date; n text;
begin
  perform public._proprio_verifier();
  if coalesce(p_montant, -1) < 0 then raise exception 'Montant invalide'; end if;
  if coalesce(p_mois, -1) not between 0 and 60 then raise exception 'Durée invalide (0 à 60 mois)'; end if;
  select nom, abonnement_fin into n, v from public.ateliers where id = p_atelier;
  if n is null then raise exception 'Atelier introuvable'; end if;
  if p_mois > 0 then
    update public.ateliers set
      abonnement = case when p_mois >= 12 then 'annuel' else 'mensuel' end,
      abonnement_fin = greatest(coalesce(abonnement_fin, current_date), current_date) + make_interval(months => p_mois),
      suspendu = case when archive_le is null then false else suspendu end
    where id = p_atelier returning abonnement_fin into v;
  end if;
  insert into public.plateforme_paiements(atelier_id, atelier_nom, montant, mode, duree_mois, note)
    values (p_atelier, n, p_montant, coalesce(p_mode, 'autre'), p_mois, nullif(trim(p_note), ''));
  perform public._proprio_log(p_atelier, 'paiement', coalesce(p_mode, 'autre') || case when p_mois > 0 then ' · +' || p_mois || ' mois' else '' end, p_montant);
  return v;
end $$;

create or replace function public.proprio_supprimer_paiement(p_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare p public.plateforme_paiements;
begin
  perform public._proprio_verifier();
  delete from public.plateforme_paiements where id = p_id returning * into p;
  if not found then raise exception 'Paiement introuvable'; end if;
  insert into public.plateforme_journal(atelier_id, atelier_nom, action, details, montant)
    values (p.atelier_id, p.atelier_nom, 'paiement_annule', p.mode, p.montant);
end $$;

create or replace function public.proprio_paiements()
returns setof public.plateforme_paiements
language plpgsql stable security definer set search_path = '' as $$
begin
  perform public._proprio_verifier();
  return query select * from public.plateforme_paiements order by created_at desc limit 1000;
end $$;

create or replace function public.proprio_valider_demande(p_id uuid) returns date
language plpgsql security definer set search_path = '' as $$
declare d public.demandes_abonnement; p public.packs; v date; n text;
begin
  perform public._proprio_verifier();
  select * into d from public.demandes_abonnement where id = p_id and statut = 'attente' for update;
  if not found then raise exception 'Demande introuvable ou déjà traitée'; end if;
  select * into p from public.packs where id = d.pack_id;
  update public.ateliers set
    abonnement = case when p.duree_mois >= 12 then 'annuel' else 'mensuel' end,
    abonnement_fin = greatest(coalesce(abonnement_fin, current_date), current_date) + make_interval(months => p.duree_mois),
    max_employes = p.max_employes,
    suspendu = case when archive_le is null then false else suspendu end
  where id = d.atelier_id returning abonnement_fin, nom into v, n;
  update public.demandes_abonnement set statut = 'validee', traitee_le = now() where id = p_id;
  insert into public.plateforme_paiements(atelier_id, atelier_nom, montant, mode, duree_mois, note, demande_id)
    values (d.atelier_id, n, d.montant, 'baridimob', p.duree_mois, 'Pack ' || p.nom, d.id);
  perform public._proprio_log(d.atelier_id, 'paiement', 'BaridiMob · pack ' || p.nom || ' · +' || p.duree_mois || ' mois', d.montant);
  return v;
end $$;

create or replace function public.proprio_refuser_demande(p_id uuid, p_motif text) returns void
language plpgsql security definer set search_path = '' as $$
declare a uuid;
begin
  perform public._proprio_verifier();
  update public.demandes_abonnement set statut = 'refusee', motif = nullif(trim(p_motif), ''), traitee_le = now()
  where id = p_id and statut = 'attente' returning atelier_id into a;
  if a is not null then perform public._proprio_log(a, 'paiement_refuse', nullif(trim(p_motif), '')); end if;
end $$;

-- ------------------------------------------------------------ journal et tableau de bord
create or replace function public.proprio_journal(p_atelier uuid default null)
returns setof public.plateforme_journal
language plpgsql stable security definer set search_path = '' as $$
begin
  perform public._proprio_verifier();
  return query select * from public.plateforme_journal j
    where p_atelier is null or j.atelier_id = p_atelier order by j.created_at desc limit 500;
end $$;

create or replace function public.proprio_tableau() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare r jsonb;
begin
  perform public._proprio_verifier();
  select jsonb_build_object(
    'mois', coalesce((select sum(montant) from public.plateforme_paiements where created_at >= date_trunc('month', now())), 0),
    'mois_precedent', coalesce((select sum(montant) from public.plateforme_paiements
                                where created_at >= date_trunc('month', now()) - interval '1 month' and created_at < date_trunc('month', now())), 0),
    'annee', coalesce((select sum(montant) from public.plateforme_paiements where created_at >= date_trunc('year', now())), 0),
    'total', coalesce((select sum(montant) from public.plateforme_paiements), 0),
    'demandes', (select count(*) from public.demandes_abonnement where statut = 'attente'),
    'courbe', coalesce((
      select jsonb_agg(jsonb_build_object('mois', to_char(m, 'YYYY-MM'), 'montant', coalesce(s, 0)) order by m)
      from generate_series(date_trunc('month', now()) - interval '11 months', date_trunc('month', now()), interval '1 month') m
      left join lateral (select sum(p.montant) s from public.plateforme_paiements p
                         where p.created_at >= m and p.created_at < m + interval '1 month') x on true), '[]'::jsonb)
  ) into r;
  return r;
end $$;

-- ------------------------------------------------------------ packs : suppression si jamais utilisé
create or replace function public.proprio_supprimer_pack(p_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform public._proprio_verifier();
  if exists (select 1 from public.demandes_abonnement where pack_id = p_id) then
    raise exception 'Ce pack a déjà été demandé : masquez-le au lieu de le supprimer';
  end if;
  delete from public.packs where id = p_id;
end $$;

-- ------------------------------------------------------------ droits
do $$
declare f text;
begin
  foreach f in array array[
    'public.proprio_ateliers()', 'public.proprio_definir_abonnement(uuid, text, date)', 'public.proprio_prolonger(uuid, int, text)',
    'public.proprio_illimite(uuid)', 'public.proprio_suspendre(uuid, boolean)', 'public.proprio_max_employes(uuid, int)',
    'public.proprio_note(uuid, text)', 'public.proprio_archiver(uuid, boolean)', 'public.proprio_supprimer_atelier(uuid, text)',
    'public.proprio_paiement_manuel(uuid, numeric, int, text, text)', 'public.proprio_supprimer_paiement(uuid)', 'public.proprio_paiements()',
    'public.proprio_valider_demande(uuid)', 'public.proprio_refuser_demande(uuid, text)', 'public.proprio_journal(uuid)',
    'public.proprio_tableau()', 'public.proprio_supprimer_pack(uuid)']
  loop
    execute 'revoke execute on function ' || f || ' from anon, public';
    execute 'grant execute on function ' || f || ' to authenticated';
  end loop;
end $$;
