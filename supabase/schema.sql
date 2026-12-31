-- =====================================================
-- PROFAYCEL — Base de données complète
-- À exécuter UNE SEULE FOIS dans un nouveau projet Supabase :
-- Dashboard → SQL Editor → New query → coller tout → Run
-- =====================================================


-- -----------------------------------------------------
-- 1. ADMIN
-- L'admin est reconnu par son email (vérifié par Supabase),
-- pas par user_metadata que chaque utilisateur peut modifier.
-- -----------------------------------------------------

create or replace function public.is_admin()
returns boolean
language sql
stable
set search_path = ''
as $$
    select lower(coalesce(auth.jwt() ->> 'email', '')) = 'faycel.khlifiii@gmail.com';
$$;


-- -----------------------------------------------------
-- 2. TABLES
-- -----------------------------------------------------

create table if not exists public.classes (
    id          bigint generated always as identity primary key,
    nom         text not null,
    niveau      text,
    groupe      text,
    enseignant  text,
    statut      text default 'active',
    created_at  timestamptz not null default now()
);

create table if not exists public.parents (
    id          bigint generated always as identity primary key,
    user_id     uuid references auth.users (id) on delete set null,
    nom         text not null,
    prenom      text not null,
    email       text,
    telephone   text,
    statut      text default 'actif',
    created_at  timestamptz not null default now()
);

create table if not exists public.eleves (
    id          bigint generated always as identity primary key,
    user_id     uuid references auth.users (id) on delete set null,
    parent_id   bigint references public.parents (id) on delete set null,
    nom         text not null,
    prenom      text not null,
    email       text,
    telephone   text,
    classe      text,
    statut      text default 'actif',
    created_at  timestamptz not null default now()
);

create table if not exists public.cours (
    id          bigint generated always as identity primary key,
    titre       text not null,
    matiere     text,
    niveau      text,
    classe      text,
    trimestre   int,
    categorie   text,
    numero      int,
    statut      text default 'publie',
    created_at  timestamptz not null default now()
);

create table if not exists public.devoirs (
    id           bigint generated always as identity primary key,
    titre        text not null,
    matiere      text,
    classe       text,
    date_limite  date,
    statut       text,
    created_at   timestamptz not null default now()
);

create table if not exists public.seances (
    id           bigint generated always as identity primary key,
    matiere      text not null,
    classe       text,
    date_seance  date,
    heure_debut  time,
    heure_fin    time,
    salle        text,
    lien_visio   text,
    statut       text default 'prévue',
    created_at   timestamptz not null default now()
);

create table if not exists public.resultats (
    id               bigint generated always as identity primary key,
    eleve_id         bigint references public.eleves (id) on delete cascade,
    matiere          text,
    evaluation       text,
    note             numeric,
    bareme           numeric default 20,
    date_evaluation  date,
    created_at       timestamptz not null default now()
);

create table if not exists public.documents (
    id            bigint generated always as identity primary key,
    nom           text not null,
    type_fichier  text,
    niveau        text,
    lien          text,
    classe        text,
    statut        text,
    created_at    timestamptz not null default now()
);

create table if not exists public.annonces (
    id              bigint generated always as identity primary key,
    titre           text not null,
    type_annonce    text,
    destinataires   text,
    statut          text,
    created_at      timestamptz not null default now()
);


-- -----------------------------------------------------
-- 3. LIAISON AUTOMATIQUE COMPTE ↔ FICHE
-- Quand un élève ou un parent crée son compte avec le même
-- email que sa fiche, la fiche est liée automatiquement
-- (et inversement quand l'admin crée la fiche après).
-- Les fonctions sont dans le schéma "prive", non exposé par l'API.
-- -----------------------------------------------------

create schema if not exists prive;

create or replace function prive.lier_compte_nouvel_utilisateur()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
    update public.eleves  set user_id = new.id
        where user_id is null and lower(email) = lower(new.email);
    update public.parents set user_id = new.id
        where user_id is null and lower(email) = lower(new.email);
    return new;
end;
$$;

drop trigger if exists on_auth_user_created_lier on auth.users;
create trigger on_auth_user_created_lier
    after insert on auth.users
    for each row execute function prive.lier_compte_nouvel_utilisateur();

create or replace function prive.lier_fiche_compte_existant()
returns trigger
language plpgsql
security definer
set search_path = public, auth
as $$
begin
    if new.user_id is null and new.email is not null and new.email <> '' then
        select id into new.user_id
            from auth.users
            where lower(email) = lower(new.email)
            limit 1;
    end if;
    return new;
end;
$$;

drop trigger if exists eleves_lier_compte on public.eleves;
create trigger eleves_lier_compte
    before insert or update of email on public.eleves
    for each row execute function prive.lier_fiche_compte_existant();

drop trigger if exists parents_lier_compte on public.parents;
create trigger parents_lier_compte
    before insert or update of email on public.parents
    for each row execute function prive.lier_fiche_compte_existant();


-- -----------------------------------------------------
-- 4. SÉCURITÉ (Row Level Security)
-- -----------------------------------------------------

alter table public.classes   enable row level security;
alter table public.parents   enable row level security;
alter table public.eleves    enable row level security;
alter table public.cours     enable row level security;
alter table public.devoirs   enable row level security;
alter table public.seances   enable row level security;
alter table public.resultats enable row level security;
alter table public.documents enable row level security;
alter table public.annonces  enable row level security;

-- L'admin peut tout faire sur toutes les tables
do $$
declare
    t text;
begin
    foreach t in array array['classes','parents','eleves','cours','devoirs',
                             'seances','resultats','documents','annonces']
    loop
        execute format('drop policy if exists admin_tout on public.%I', t);
        execute format(
            'create policy admin_tout on public.%I for all to authenticated
             using (public.is_admin()) with check (public.is_admin())', t);
    end loop;
end $$;

-- Contenu pédagogique : lisible par tous les utilisateurs connectés
do $$
declare
    t text;
begin
    foreach t in array array['classes','cours','devoirs','seances','documents','annonces']
    loop
        execute format('drop policy if exists lecture_connectes on public.%I', t);
        execute format(
            'create policy lecture_connectes on public.%I for select to authenticated
             using (true)', t);
    end loop;
end $$;

-- Un parent voit sa propre fiche
drop policy if exists parent_sa_fiche on public.parents;
create policy parent_sa_fiche on public.parents
    for select to authenticated
    using (user_id = auth.uid());

-- Un élève voit sa fiche ; un parent voit la fiche de ses enfants
drop policy if exists eleve_sa_fiche on public.eleves;
create policy eleve_sa_fiche on public.eleves
    for select to authenticated
    using (
        user_id = auth.uid()
        or parent_id in (select id from public.parents where user_id = auth.uid())
    );

-- Résultats : l'élève voit les siens, le parent ceux de ses enfants
drop policy if exists resultats_eleve_parent on public.resultats;
create policy resultats_eleve_parent on public.resultats
    for select to authenticated
    using (
        eleve_id in (
            select id from public.eleves
            where user_id = auth.uid()
               or parent_id in (select id from public.parents where user_id = auth.uid())
        )
    );


-- -----------------------------------------------------
-- 5. SUIVI : CODE D'ACCÈS, PRÉSENCES, PAIEMENTS
-- -----------------------------------------------------

alter table public.eleves add column if not exists code_acces text unique;
alter table public.eleves add column if not exists date_debut date;
alter table public.eleves add column if not exists seances_anterieures int not null default 0;
alter table public.eleves add column if not exists tarif_mensuel numeric not null default 100;
alter table public.parents add column if not exists lien_parente text;

-- Code lisible, sans caractères ambigus (0/O, 1/I/L)
create or replace function prive.generer_code()
returns text
language plpgsql
set search_path = ''
as $$
declare
    alphabet text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
    code text;
begin
    loop
        code := 'PF-';
        for i in 1..6 loop
            code := code || substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1);
        end loop;
        exit when not exists (select 1 from public.eleves where code_acces = code);
    end loop;
    return code;
end;
$$;

create or replace function prive.eleve_code_defaut()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
    if new.code_acces is null or new.code_acces = '' then
        new.code_acces := prive.generer_code();
    end if;
    return new;
end;
$$;

create trigger eleves_code_defaut
    before insert on public.eleves
    for each row execute function prive.eleve_code_defaut();

create table if not exists public.presences (
    id          bigint generated always as identity primary key,
    seance_id   bigint not null references public.seances (id) on delete cascade,
    eleve_id    bigint not null references public.eleves (id) on delete cascade,
    present     boolean not null default true,
    created_at  timestamptz not null default now(),
    unique (seance_id, eleve_id)
);

-- Une mensualité = 4 séances
create table if not exists public.paiements (
    id             bigint generated always as identity primary key,
    eleve_id       bigint not null references public.eleves (id) on delete cascade,
    date_paiement  date not null default current_date,
    montant        numeric not null default 100,
    note           text,
    created_at     timestamptz not null default now()
);

alter table public.presences enable row level security;
alter table public.paiements enable row level security;

create policy admin_tout on public.presences for all to authenticated
    using (public.is_admin()) with check (public.is_admin());
create policy admin_tout on public.paiements for all to authenticated
    using (public.is_admin()) with check (public.is_admin());

create policy presences_eleve_parent on public.presences
    for select to authenticated
    using (
        eleve_id in (
            select id from public.eleves
            where user_id = auth.uid()
               or parent_id in (select id from public.parents where user_id = auth.uid())
        )
    );

create policy paiements_eleve_parent on public.paiements
    for select to authenticated
    using (
        eleve_id in (
            select id from public.eleves
            where user_id = auth.uid()
               or parent_id in (select id from public.parents where user_id = auth.uid())
        )
    );

-- Lier son compte (parent ou élève) à une fiche élève avec le code reçu par WhatsApp
create or replace function public.utiliser_code(code text)
returns json
language plpgsql
security definer
set search_path = ''
as $$
declare
    uid uuid := auth.uid();
    role_utilisateur text := coalesce(auth.jwt() -> 'user_metadata' ->> 'role', 'eleve');
    nom_utilisateur text := coalesce(auth.jwt() -> 'user_metadata' ->> 'nom',
                                     auth.jwt() -> 'user_metadata' ->> 'full_name',
                                     auth.jwt() ->> 'email');
    e public.eleves%rowtype;
    p_id bigint;
    ancien_parent public.parents%rowtype;
begin
    if uid is null then
        raise exception 'Non connecté';
    end if;

    select * into e from public.eleves
        where code_acces = upper(trim(code));

    if not found then
        raise exception 'Code invalide';
    end if;

    if role_utilisateur = 'parent' then

        select id into p_id from public.parents where user_id = uid limit 1;

        if e.parent_id is not null then
            select * into ancien_parent from public.parents where id = e.parent_id;

            if ancien_parent.user_id is not null and ancien_parent.user_id <> uid then
                raise exception 'Cet élève est déjà lié à un autre compte parent';
            end if;

            -- La fiche parent créée par l'enseignant devient celle de ce compte
            if p_id is null and ancien_parent.user_id is null then
                update public.parents set user_id = uid where id = ancien_parent.id;
                p_id := ancien_parent.id;
            end if;
        end if;

        if p_id is null then
            insert into public.parents (nom, prenom, user_id)
                values ('', coalesce(nom_utilisateur, 'Parent'), uid)
                returning id into p_id;
        end if;

        update public.eleves set parent_id = p_id where id = e.id;

    else

        if e.user_id is not null and e.user_id <> uid then
            raise exception 'Ce code est déjà utilisé par un autre compte élève';
        end if;

        -- La fiche « à distance » créée automatiquement pour ce compte est archivée
        update public.eleves
            set user_id = null, statut = 'archive'
            where user_id = uid and id <> e.id;

        update public.eleves set user_id = uid where id = e.id;

    end if;

    return json_build_object('prenom', e.prenom, 'nom', e.nom, 'classe', e.classe);
end;
$$;

revoke execute on function public.utiliser_code(text) from anon, public;
grant execute on function public.utiliser_code(text) to authenticated;


-- -----------------------------------------------------
-- 6. PRÉSENTIEL / À DISTANCE
-- -----------------------------------------------------

alter table public.eleves add column if not exists mode text not null default 'distance'
    check (mode in ('presentiel', 'distance'));

-- Un compte « élève » créé en ligne reçoit automatiquement sa fiche « à distance »
-- (à la création, ou quand le rôle est choisi après une connexion Google)
create or replace function prive.creer_fiche_distance()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
    if coalesce(new.raw_user_meta_data ->> 'role', '') = 'eleve'
       and not exists (select 1 from public.eleves where user_id = new.id) then

        insert into public.eleves (nom, prenom, email, user_id, mode, statut, classe)
        values (
            '',
            coalesce(
                nullif(new.raw_user_meta_data ->> 'nom', ''),
                nullif(new.raw_user_meta_data ->> 'full_name', ''),
                nullif(new.raw_user_meta_data ->> 'name', ''),
                split_part(new.email, '@', 1)
            ),
            new.email,
            new.id,
            'distance',
            'actif',
            nullif(new.raw_user_meta_data ->> 'niveau', '')
        );

    end if;

    return new;
end;
$$;

create trigger on_auth_user_zz_fiche_distance
    after insert or update of raw_user_meta_data on auth.users
    for each row execute function prive.creer_fiche_distance();


-- Un élève à distance sans niveau le choisit une seule fois depuis son espace
create or replace function public.choisir_niveau(niveau text)
returns json
language plpgsql
security definer
set search_path = ''
as $$
declare
    uid uuid := auth.uid();
    n int;
begin
    if uid is null then
        raise exception 'Non connecté';
    end if;

    if niveau not in ('7 أساسي', '8 أساسي', '9 أساسي', '1 ثانوي', '2 ثانوي', '3 ثانوي', 'باكالوريا') then
        raise exception 'Niveau inconnu';
    end if;

    update public.eleves
        set classe = niveau
        where user_id = uid and mode = 'distance' and coalesce(classe, '') = '';

    get diagnostics n = row_count;

    if n = 0 then
        raise exception 'Niveau déjà choisi : demandez au professeur pour le changer';
    end if;

    return json_build_object('classe', niveau);
end;
$$;

revoke execute on function public.choisir_niveau(text) from anon, public;
grant execute on function public.choisir_niveau(text) to authenticated;


-- =================================================
-- 7. DOCUMENTS : TRIMESTRE, MATIÈRE, FICHIERS (photos / PDF)
-- =================================================

alter table public.documents add column if not exists trimestre int check (trimestre in (1, 2, 3));
alter table public.documents add column if not exists matiere text;
alter table public.documents add column if not exists fichiers jsonb not null default '[]'::jsonb;

-- les élèves et parents ne voient que les documents publiés
alter policy lecture_connectes on public.documents using (statut = 'publie');

-- stockage des photos et PDF (lecture publique, envoi réservé au professeur)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('documents', 'documents', true, 15728640,
        array['image/jpeg', 'image/png', 'image/webp', 'image/heic', 'image/heif', 'application/pdf'])
on conflict (id) do nothing;

create policy documents_admin_envoi on storage.objects
    for insert to authenticated with check (bucket_id = 'documents' and public.is_admin());
create policy documents_admin_modif on storage.objects
    for update to authenticated using (bucket_id = 'documents' and public.is_admin());
create policy documents_admin_retrait on storage.objects
    for delete to authenticated using (bucket_id = 'documents' and public.is_admin());


-- =================================================
-- 8. NUMÉRO DE SÉRIE + NIVEAUX : 7, 8, 9 أساسي et 1 ثانوي
-- =================================================

-- la correction prend le même numéro que sa série (affichées ensemble)
alter table public.documents add column if not exists numero int check (numero between 1 and 50);

create or replace function public.choisir_niveau(niveau text)
 returns json
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
    uid uuid := auth.uid();
    n int;
begin
    if uid is null then
        raise exception 'Non connecté';
    end if;

    if niveau not in ('7 أساسي', '8 أساسي', '9 أساسي', '1 ثانوي') then
        raise exception 'Niveau inconnu';
    end if;

    update public.eleves
        set classe = niveau
        where user_id = uid and mode = 'distance' and coalesce(classe, '') = '';

    get diagnostics n = row_count;

    if n = 0 then
        raise exception 'Niveau déjà choisi : demandez au professeur pour le changer';
    end if;

    return json_build_object('classe', niveau);
end;
$function$;


-- =================================================
-- 9. PAIEMENTS EN NOMBRE DE SÉANCES (1 séance = 25 DT)
-- =================================================

alter table public.paiements add column if not exists seances int not null default 4 check (seances > 0);


-- =================================================
-- 10. COURS PAR NIVEAUX (parcours) : PROGRESSION + CERTIFICATS
-- =================================================

-- Progression d'un élève dans une leçon (une ligne par élève et par leçon)
create table if not exists public.progression (
    id            bigint generated always as identity primary key,
    user_id       uuid not null default auth.uid() references auth.users (id) on delete cascade,
    lecon         text not null,                      -- ex. '8-maths-divisibilite'
    etoiles       int[] not null default '{}',        -- étoiles (1 à 3) par niveau, 0 = pas fait
    erreurs       jsonb not null default '{}'::jsonb, -- erreurs par question : {"2-3": 4, ...}
    examen_score  int,                                -- meilleure note à l'examen réussi
    examen_total  int,
    examen_essais int not null default 0,
    examen_le     timestamptz,
    updated_at    timestamptz not null default now(),
    unique (user_id, lecon)
);

-- Certificats : numéro unique, nom tiré de la fiche élève (pas modifiable par l'élève)
create sequence if not exists public.certificat_seq start 1;

create table if not exists public.certificats (
    id          bigint generated always as identity primary key,
    numero      text not null unique,                 -- ex. 'PF-2026-0001'
    user_id     uuid not null references auth.users (id) on delete cascade,
    lecon       text not null,
    titre       text not null,
    nom_complet text not null,
    niveau      text,
    score       int,
    total       int,
    etoiles     int,
    delivre_le  timestamptz not null default now(),
    unique (user_id, lecon)
);

alter table public.progression enable row level security;
alter table public.certificats enable row level security;

create policy admin_tout on public.progression for all to authenticated
    using (public.is_admin()) with check (public.is_admin());
create policy admin_tout on public.certificats for all to authenticated
    using (public.is_admin()) with check (public.is_admin());

-- L'élève lit et écrit SA progression
create policy progression_eleve on public.progression for all to authenticated
    using (user_id = auth.uid()) with check (user_id = auth.uid());

-- Le parent lit la progression et les certificats de ses enfants
create policy progression_parent on public.progression for select to authenticated
    using (user_id in (select e.user_id from public.eleves e
                       join public.parents p on p.id = e.parent_id
                       where p.user_id = auth.uid()));

create policy certificats_lecture on public.certificats for select to authenticated
    using (user_id = auth.uid()
           or user_id in (select e.user_id from public.eleves e
                          join public.parents p on p.id = e.parent_id
                          where p.user_id = auth.uid()));

-- Délivrer le certificat (une seule fois par leçon) après la réussite de l'examen
create or replace function public.delivrer_certificat(p_lecon text, p_titre text)
 returns json
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
    uid uuid := auth.uid();
    pr public.progression;
    c public.certificats;
    e public.eleves;
    nom text;
    nb int;
begin
    if uid is null then
        raise exception 'Non connecté';
    end if;

    select * into c from public.certificats where user_id = uid and lecon = p_lecon;
    if found then
        return row_to_json(c);
    end if;

    select * into pr from public.progression where user_id = uid and lecon = p_lecon;
    if not found or pr.examen_score is null then
        raise exception 'Examen non réussi';
    end if;

    select * into e from public.eleves where user_id = uid order by id limit 1;
    nom := trim(coalesce(e.prenom, '') || ' ' || coalesce(e.nom, ''));
    if nom = '' then
        select trim(coalesce(raw_user_meta_data ->> 'full_name', raw_user_meta_data ->> 'nom', ''))
            into nom from auth.users where id = uid;
    end if;
    if coalesce(nom, '') = '' then
        nom := 'تلميذ(ة) Profaycel';
    end if;

    select coalesce(sum(x), 0) into nb from unnest(pr.etoiles) as x;

    insert into public.certificats (numero, user_id, lecon, titre, nom_complet, niveau, score, total, etoiles)
    values ('PF-' || to_char(now(), 'YYYY') || '-' || lpad(nextval('public.certificat_seq')::text, 4, '0'),
            uid, p_lecon, p_titre, nom, e.classe, pr.examen_score, pr.examen_total, nb)
    returning * into c;

    return row_to_json(c);
end;
$function$;

-- Vérifier un certificat à partir de son numéro (page publique certificat.html)
create or replace function public.verifier_certificat(p_numero text)
 returns json
 language sql
 security definer
 set search_path to ''
as $function$
    select json_build_object('numero', numero, 'nom', nom_complet, 'titre', titre,
                             'niveau', niveau, 'delivre_le', delivre_le)
    from public.certificats where numero = upper(trim(p_numero));
$function$;

grant execute on function public.delivrer_certificat(text, text) to authenticated;
grant execute on function public.verifier_certificat(text) to anon, authenticated;

-- =================================================
-- 10 bis. UN CERTIFICAT PAR PARTIE (algèbre, géométrie)
-- =================================================
-- Ajouter une partie : insérer une ligne ici ET dans window.PARTIES (parcours/catalogue.js).

create table if not exists public.parties (
    id      text primary key,
    titre   text not null,
    niveau  text,
    detail  text,
    lecons  text[] not null
);
alter table public.parties enable row level security;
create policy admin_tout on public.parties for all to authenticated
    using (public.is_admin()) with check (public.is_admin());
create policy lecture_connectes on public.parties for select to authenticated using (true);

insert into public.parties (id, titre, niveau, detail, lecons) values
 ('8-algebre-t1', 'الجبر والحساب', '8 أساسي', '6 دروس · الثلاثي الأوّل',
  array['8-maths-divisibilite','8-maths-entiers-relatifs','8-maths-addition-soustraction-z','8-maths-multiplication-z','8-maths-rationnels','8-maths-addition-q']),
 ('8-geometrie-t1', 'الهندسة', '8 أساسي', 'درسان · الثلاثي الأوّل',
  array['8-geo-symetrie-centrale','8-geo-angles-paralleles']),
 ('9-algebre-t1', 'الجبر والحساب', '9 أساسي', '6 دروس · الثلاثي الأوّل',
  array['9-maths-divisibilite','9-maths-denombrement','9-maths-reels','9-maths-operations-r','9-maths-inverse-valeur-absolue','9-maths-produits-remarquables']),
 ('9-geometrie-t1', 'الهندسة', '9 أساسي', '3 دروس · الثلاثي الأوّل',
  array['9-geo-reperage','9-geo-milieux','9-geo-thales']),
 ('1-algebre-t1', 'الجبر والحساب', '1 ثانوي', '8 دروس (بالفرنسية) · الثلاثي الأوّل',
  array['1-maths-division-divisibilite','1-maths-premiers-pgcd','1-maths-ppcm-fractions','1-maths-puissances-sci','1-maths-racines-carrees','1-maths-identites-remarquables','1-maths-ordre-valeur-absolue','1-maths-intervalles-encadrement']),
 ('1-geometrie-t1', 'الهندسة', '1 ثانوي', '5 دروس (بالفرنسية) · الثلاثي الأوّل',
  array['1-maths-angles','1-maths-milieux','1-maths-thales','1-maths-trigonometrie','1-maths-relations-metriques']),
 ('7-francais-t1', 'اللغة الفرنسية', '7 أساسي', '15 درسا · الثلاثي الأوّل',
  array['7-fr-0-phrase-gn','7-fr-0-verbe-present','7-fr-1-vocabulaire','7-fr-1-types-phrases','7-fr-1-passe-compose','7-fr-1-irreguliers','7-fr-1-pronominaux','7-fr-1-orthographe','7-fr-1-lecture-recit','7-fr-2-vocabulaire','7-fr-2-phrase-simple','7-fr-2-futur','7-fr-2-orthographe-a-as','7-fr-2-dialogue','7-fr-2-lecture-recit']),
 ('8-francais-t1', 'اللغة الفرنسية', '8 أساسي', '15 درسا · الثلاثي الأوّل',
  array['8-fr-1-vocabulaire', '8-fr-1-presentatifs', '8-fr-1-recit', '8-fr-1-roles', '8-fr-1-reprise', '8-fr-1-pronoms', '8-fr-1-personnes', '8-fr-1-orthographe', '8-fr-2-vocabulaire', '8-fr-2-expansions', '8-fr-2-relatives', '8-fr-2-imparfait', '8-fr-2-passe-simple', '8-fr-2-etat', '8-fr-2-description'])
on conflict (id) do update set titre = excluded.titre, niveau = excluded.niveau, detail = excluded.detail, lecons = excluded.lecons;

alter table public.certificats add column if not exists detail text;
alter table public.certificats add column if not exists etoiles_max int;

-- delivrer_certificat_partie(p_partie) : vérifie que toutes les leçons de la partie ont un examen réussi,
-- puis crée le certificat (numéro PF-AAAA-NNNN, nom de la fiche élève, total des notes et des étoiles).
-- verifier_certificat renvoie aussi « detail ». L'ancienne delivrer_certificat (par leçon) n'est plus exécutable.
-- (Corps complet des fonctions : migration Supabase « parcours_certificats_par_partie ».)
revoke execute on function public.delivrer_certificat(text, text) from public, anon, authenticated;


-- =================================================
-- 11. ANNONCES DU PROFESSEUR (annonces-admin.html → eleve.html / parent.html)
-- =================================================

alter table public.annonces add column if not exists contenu    text;
alter table public.annonces add column if not exists lien       text;
alter table public.annonces add column if not exists lien_texte text;
alter table public.annonces add column if not exists cible      text not null default 'tous';   -- tous / eleves / parents
alter table public.annonces add column if not exists niveau     text;                            -- null = tous les niveaux
alter table public.annonces add column if not exists epingle    boolean not null default false;
alter table public.annonces add column if not exists expire_le  date;
alter table public.annonces alter column statut set default 'publie';                        -- publie / masque
do $$ begin
    alter table public.annonces add constraint annonces_cible_check check (cible in ('tous', 'eleves', 'parents'));
exception when duplicate_object then null; end $$;
alter policy lecture_connectes on public.annonces using (statut = 'publie');


-- =================================================
-- 12. PROFIL DE L'ÉLÈVE À DISTANCE + DEMANDES D'INSCRIPTION DES PARENTS
-- =================================================

-- L'élève inscrit en ligne écrit son nom et choisit son niveau une seule fois (eleve.html)
create or replace function public.completer_profil(p_prenom text, p_nom text, p_niveau text)
returns json
language plpgsql
security definer
set search_path = ''
as $function$
declare
    uid uuid := auth.uid();
    pr text := btrim(coalesce(p_prenom, ''));
    nm text := btrim(coalesce(p_nom, ''));
    n int;
begin
    if uid is null then
        raise exception 'Non connecté';
    end if;

    if char_length(pr) < 2 or char_length(pr) > 60 or char_length(nm) < 2 or char_length(nm) > 60 then
        raise exception 'Nom invalide';
    end if;

    if p_niveau not in ('7 أساسي', '8 أساسي', '9 أساسي', '1 ثانوي') then
        raise exception 'Niveau inconnu';
    end if;

    update public.eleves
        set prenom = pr, nom = nm, classe = p_niveau
        where user_id = uid and mode = 'distance' and coalesce(classe, '') = '';

    get diagnostics n = row_count;

    if n = 0 then
        raise exception 'Niveau déjà choisi : demandez au professeur pour le changer';
    end if;

    return json_build_object('prenom', pr, 'nom', nm, 'classe', p_niveau);
end;
$function$;

revoke execute on function public.completer_profil(text, text, text) from anon, public;
grant execute on function public.completer_profil(text, text, text) to authenticated;

-- Demandes d'inscription envoyées par les parents (inscription-enfant.html → onglet « Demandes » de eleves.html)
create table if not exists public.demandes_inscription (
    id            bigint generated always as identity primary key,
    prenom        text not null check (char_length(btrim(prenom)) between 2 and 60),
    nom           text not null check (char_length(btrim(nom)) between 2 and 60),
    niveau        text not null check (niveau in ('7 أساسي', '8 أساسي', '9 أساسي', '1 ثانوي')),
    etablissement text not null check (char_length(btrim(etablissement)) between 2 and 120),
    niveau_maths  text not null check (niveau_maths in ('excellent', 'moyen', 'faible')),
    whatsapp      text not null check (whatsapp ~ '^\+?[0-9]{8,15}$'),
    message       text check (message is null or char_length(message) <= 1000),
    email         text check (email is null or char_length(email) <= 120),
    statut        text not null default 'nouvelle' check (statut in ('nouvelle', 'traitee')),
    created_at    timestamptz not null default now()
);

alter table public.demandes_inscription add column if not exists email text check (email is null or char_length(email) <= 120);
alter table public.demandes_inscription add column if not exists gouvernorat text check (gouvernorat is null or char_length(gouvernorat) <= 60);
alter table public.demandes_inscription add column if not exists ville text check (ville is null or char_length(ville) <= 60);

alter table public.demandes_inscription enable row level security;

create policy admin_tout on public.demandes_inscription
    for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- les visiteurs peuvent seulement envoyer une demande (jamais lire celles des autres)
create policy envoi_public on public.demandes_inscription
    for insert to anon, authenticated with check (statut = 'nouvelle');

-- Élèves dont l'email n'est pas confirmé (administrateur seulement) : masqués dans la liste « À distance »
create or replace function public.eleves_non_confirmes()
returns setof bigint
language sql
stable
security definer
set search_path = ''
as $function$
    select e.id
    from public.eleves e
    join auth.users u on u.id = e.user_id
    where public.is_admin()
      and u.email_confirmed_at is null;
$function$;

revoke execute on function public.eleves_non_confirmes() from anon, public;
grant execute on function public.eleves_non_confirmes() to authenticated;



-- =====================================================
-- 11. DURCISSEMENT (28/10/2026) — déjà appliqué sur le projet Supabase
-- (migration « durcissement_niveaux_securite_20261028 »)
-- =====================================================

-- =====================================================
-- DURCISSEMENT 28/10/2026
--  1. chaque élève / parent ne voit que le contenu de son niveau
--  2. policies sans doublons (performance) + initplan
--  3. nettoyage des textes saisis par les visiteurs (anti-XSS)
--  4. certificats : niveau vérifié + numéro non devinable
--  5. droits inutiles retirés, index manquants, anti-spam des demandes
-- =====================================================

-- ---------- 1. Niveaux autorisés de l'utilisateur connecté ----------
create or replace function prive.niveaux_autorises()
returns text[]
language sql
stable
security definer
set search_path = ''
as $$
    select coalesce(array_agg(distinct e.classe) filter (where coalesce(e.classe, '') <> ''), array[]::text[])
    from public.eleves e
    where e.statut is distinct from 'archive'
      and (
            e.user_id = (select auth.uid())
         or e.parent_id in (select p.id from public.parents p where p.user_id = (select auth.uid()))
      );
$$;
revoke all on function prive.niveaux_autorises() from public, anon;
grant execute on function prive.niveaux_autorises() to authenticated;

-- ---------- 2. Policies ----------
-- 2a. Écriture réservée à l'administrateur (une policy par action : plus de doublons)
do $$
declare t text;
begin
    foreach t in array array['annonces','certificats','classes','cours','devoirs','documents','eleves',
                             'paiements','parents','parties','presences','resultats','seances'] loop
        execute format('drop policy if exists admin_tout on public.%I', t);
        execute format('drop policy if exists admin_ecriture_insert on public.%I', t);
        execute format('drop policy if exists admin_ecriture_update on public.%I', t);
        execute format('drop policy if exists admin_ecriture_delete on public.%I', t);
        execute format('create policy admin_ecriture_insert on public.%I for insert to authenticated with check ((select public.is_admin()))', t);
        execute format('create policy admin_ecriture_update on public.%I for update to authenticated using ((select public.is_admin())) with check ((select public.is_admin()))', t);
        execute format('create policy admin_ecriture_delete on public.%I for delete to authenticated using ((select public.is_admin()))', t);
    end loop;
end $$;

-- 2b. Lecture : contenu limité au niveau de l'élève (ou de ses enfants pour un parent)
drop policy if exists lecture_connectes on public.documents;
create policy documents_lecture on public.documents for select to authenticated using (
    (select public.is_admin())
    or (statut = 'publie' and (coalesce(classe, '') = '' or classe = any (((select prive.niveaux_autorises()))::text[])))
);

drop policy if exists lecture_connectes on public.seances;
create policy seances_lecture on public.seances for select to authenticated using (
    (select public.is_admin())
    or (classe is not null and classe = any (((select prive.niveaux_autorises()))::text[]))
);

drop policy if exists lecture_connectes on public.annonces;
create policy annonces_lecture on public.annonces for select to authenticated using (
    (select public.is_admin())
    or (statut = 'publie' and (coalesce(niveau, '') = '' or niveau = any (((select prive.niveaux_autorises()))::text[])))
);

drop policy if exists lecture_connectes on public.cours;
create policy cours_lecture on public.cours for select to authenticated using (
    (select public.is_admin())
    or (coalesce(statut, 'publie') = 'publie'
        and (coalesce(coalesce(classe, niveau), '') = '' or coalesce(classe, niveau) = any (((select prive.niveaux_autorises()))::text[])))
);

drop policy if exists lecture_connectes on public.devoirs;
create policy devoirs_lecture on public.devoirs for select to authenticated using (
    (select public.is_admin())
    or (coalesce(classe, '') = '' or classe = any (((select prive.niveaux_autorises()))::text[]))
);

drop policy if exists lecture_connectes on public.parties;
create policy parties_lecture on public.parties for select to authenticated using (
    (select public.is_admin())
    or (niveau is not null and niveau = any (((select prive.niveaux_autorises()))::text[]))
);

-- 2c. Fiches personnelles (administrateur + propriétaire + parent)
drop policy if exists eleve_sa_fiche on public.eleves;
create policy eleves_lecture on public.eleves for select to authenticated using (
    (select public.is_admin())
    or user_id = (select auth.uid())
    or parent_id in (select p.id from public.parents p where p.user_id = (select auth.uid()))
);

drop policy if exists parent_sa_fiche on public.parents;
create policy parents_lecture on public.parents for select to authenticated using (
    (select public.is_admin()) or user_id = (select auth.uid())
);

drop policy if exists paiements_eleve_parent on public.paiements;
create policy paiements_lecture on public.paiements for select to authenticated using (
    (select public.is_admin())
    or eleve_id in (select e.id from public.eleves e
                    where e.user_id = (select auth.uid())
                       or e.parent_id in (select p.id from public.parents p where p.user_id = (select auth.uid())))
);

drop policy if exists presences_eleve_parent on public.presences;
create policy presences_lecture on public.presences for select to authenticated using (
    (select public.is_admin())
    or eleve_id in (select e.id from public.eleves e
                    where e.user_id = (select auth.uid())
                       or e.parent_id in (select p.id from public.parents p where p.user_id = (select auth.uid())))
);

drop policy if exists resultats_eleve_parent on public.resultats;
create policy resultats_lecture on public.resultats for select to authenticated using (
    (select public.is_admin())
    or eleve_id in (select e.id from public.eleves e
                    where e.user_id = (select auth.uid())
                       or e.parent_id in (select p.id from public.parents p where p.user_id = (select auth.uid())))
);

drop policy if exists certificats_lecture on public.certificats;
create policy certificats_lecture on public.certificats for select to authenticated using (
    (select public.is_admin())
    or user_id = (select auth.uid())
    or user_id in (select e.user_id from public.eleves e
                   join public.parents p on p.id = e.parent_id
                   where p.user_id = (select auth.uid()))
);

-- 2d. Progression (l'élève écrit la sienne ; le parent lit celle de ses enfants)
drop policy if exists admin_tout on public.progression;
drop policy if exists progression_eleve on public.progression;
drop policy if exists progression_parent on public.progression;
create policy progression_lecture on public.progression for select to authenticated using (
    (select public.is_admin())
    or user_id = (select auth.uid())
    or user_id in (select e.user_id from public.eleves e
                   join public.parents p on p.id = e.parent_id
                   where p.user_id = (select auth.uid()))
);
create policy progression_insert on public.progression for insert to authenticated
    with check ((select public.is_admin()) or user_id = (select auth.uid()));
create policy progression_update on public.progression for update to authenticated
    using ((select public.is_admin()) or user_id = (select auth.uid()))
    with check ((select public.is_admin()) or user_id = (select auth.uid()));
create policy progression_delete on public.progression for delete to authenticated
    using ((select public.is_admin()) or user_id = (select auth.uid()));

-- 2e. Demandes d'inscription (formulaire public : envoi seulement ; lecture = admin)
drop policy if exists admin_tout on public.demandes_inscription;
create policy demandes_lecture on public.demandes_inscription for select to authenticated using ((select public.is_admin()));
create policy demandes_modif on public.demandes_inscription for update to authenticated
    using ((select public.is_admin())) with check ((select public.is_admin()));
create policy demandes_suppr on public.demandes_inscription for delete to authenticated using ((select public.is_admin()));

-- ---------- 3. Textes saisis par les visiteurs : on retire < > " ` ----------
create or replace function prive.nettoyer_eleves()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
    new.prenom    := regexp_replace(new.prenom,    '[<>"`]', '', 'g');
    new.nom       := regexp_replace(new.nom,       '[<>"`]', '', 'g');
    new.email     := regexp_replace(new.email,     '[<>"`]', '', 'g');
    new.telephone := regexp_replace(new.telephone, '[<>"`]', '', 'g');
    new.classe    := regexp_replace(new.classe,    '[<>"`]', '', 'g');
    return new;
end;
$$;
drop trigger if exists eleves_a_nettoyer on public.eleves;
create trigger eleves_a_nettoyer before insert or update on public.eleves
    for each row execute function prive.nettoyer_eleves();

create or replace function prive.nettoyer_parents()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
    new.prenom       := regexp_replace(new.prenom,       '[<>"`]', '', 'g');
    new.nom          := regexp_replace(new.nom,          '[<>"`]', '', 'g');
    new.email        := regexp_replace(new.email,        '[<>"`]', '', 'g');
    new.telephone    := regexp_replace(new.telephone,    '[<>"`]', '', 'g');
    new.lien_parente := regexp_replace(new.lien_parente, '[<>"`]', '', 'g');
    return new;
end;
$$;
drop trigger if exists parents_a_nettoyer on public.parents;
create trigger parents_a_nettoyer before insert or update on public.parents
    for each row execute function prive.nettoyer_parents();

-- Demandes d'inscription : nettoyage + anti-spam (3 par numéro WhatsApp et par jour, 40 par heure)
create or replace function prive.controler_demande()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
    new.prenom        := regexp_replace(new.prenom,        '[<>"`]', '', 'g');
    new.nom           := regexp_replace(new.nom,           '[<>"`]', '', 'g');
    new.etablissement := regexp_replace(new.etablissement, '[<>"`]', '', 'g');
    new.message       := regexp_replace(new.message,       '[<>"`]', '', 'g');
    new.email         := regexp_replace(new.email,         '[<>"`]', '', 'g');
    new.gouvernorat   := regexp_replace(new.gouvernorat,   '[<>"`]', '', 'g');
    new.ville         := regexp_replace(new.ville,         '[<>"`]', '', 'g');
    if tg_op = 'INSERT' then
        if (select count(*) from public.demandes_inscription
             where whatsapp = new.whatsapp and created_at > now() - interval '1 day') >= 3 then
            raise exception 'Trop de demandes avec ce numéro. Réessayez demain.';
        end if;
        if (select count(*) from public.demandes_inscription
             where created_at > now() - interval '1 hour') >= 40 then
            raise exception 'Trop de demandes en ce moment. Réessayez dans une heure.';
        end if;
    end if;
    return new;
end;
$$;
drop trigger if exists demandes_a_controler on public.demandes_inscription;
create trigger demandes_a_controler before insert or update on public.demandes_inscription
    for each row execute function prive.controler_demande();

-- Progression : « erreurs » ne doit contenir que des nombres
create or replace function prive.valider_progression()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
    if jsonb_typeof(new.erreurs) is distinct from 'object'
       or exists (select 1 from jsonb_each(new.erreurs) j where jsonb_typeof(j.value) <> 'number') then
        raise exception 'Données de progression invalides';
    end if;
    return new;
end;
$$;
drop trigger if exists progression_a_valider on public.progression;
create trigger progression_a_valider before insert or update on public.progression
    for each row execute function prive.valider_progression();

-- ---------- 4. Certificats : niveau vérifié + numéro non devinable ----------
create or replace function public.delivrer_certificat_partie(p_partie text)
returns json
language plpgsql
security definer
set search_path = ''
as $$
declare
    uid uuid := auth.uid();
    pa public.parties;
    c public.certificats;
    e public.eleves;
    nom text;
    nb_ok int; v_score int; v_total int; v_et int; v_etmax int;
begin
    if uid is null then
        raise exception 'Non connecté';
    end if;

    select * into c from public.certificats where user_id = uid and lecon = p_partie;
    if found then
        return row_to_json(c);
    end if;

    select * into pa from public.parties where id = p_partie;
    if not found then
        raise exception 'Partie inconnue';
    end if;

    select * into e from public.eleves where user_id = uid and statut is distinct from 'archive' order by id limit 1;

    -- un élève ne reçoit que les certificats de son niveau (l'administrateur peut tout tester)
    if not public.is_admin() and coalesce(e.classe, '') is distinct from coalesce(pa.niveau, '') then
        raise exception 'Cette partie ne correspond pas à votre niveau';
    end if;

    select count(*), coalesce(sum(examen_score), 0), coalesce(sum(examen_total), 0),
           coalesce(sum((select coalesce(sum(x), 0) from unnest(etoiles) as x)), 0),
           coalesce(sum(coalesce(array_length(etoiles, 1), 0) * 3), 0)
      into nb_ok, v_score, v_total, v_et, v_etmax
      from public.progression
     where user_id = uid and lecon = any(pa.lecons) and examen_score is not null;

    if nb_ok < array_length(pa.lecons, 1) then
        raise exception 'Toutes les leçons ne sont pas encore réussies';
    end if;

    nom := trim(coalesce(e.prenom, '') || ' ' || coalesce(e.nom, ''));
    if nom = '' then
        select trim(coalesce(raw_user_meta_data ->> 'full_name', raw_user_meta_data ->> 'nom', ''))
            into nom from auth.users where id = uid;
        nom := regexp_replace(coalesce(nom, ''), '[<>"`]', '', 'g');
    end if;
    if coalesce(nom, '') = '' then
        nom := 'تلميذ(ة) Profaycel';
    end if;

    insert into public.certificats (numero, user_id, lecon, titre, detail, nom_complet, niveau, score, total, etoiles, etoiles_max)
    values ('PF-' || to_char(now(), 'YYYY') || '-' || lpad(nextval('public.certificat_seq')::text, 4, '0')
                || '-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6)),
            uid, p_partie, pa.titre, pa.detail, nom, coalesce(e.classe, pa.niveau), v_score, v_total, v_et, v_etmax)
    returning * into c;

    return row_to_json(c);
end;
$$;
revoke all on function public.delivrer_certificat_partie(text) from public, anon;
grant execute on function public.delivrer_certificat_partie(text) to authenticated;

-- ---------- 5. Droits, index ----------
revoke truncate, references, trigger on all tables in schema public from anon, authenticated;
revoke insert, update, delete on all tables in schema public from anon;
grant insert on public.demandes_inscription to anon;

create index if not exists eleves_parent_id_idx    on public.eleves (parent_id);
create index if not exists eleves_user_id_idx      on public.eleves (user_id);
create index if not exists paiements_eleve_id_idx  on public.paiements (eleve_id);
create index if not exists parents_user_id_idx     on public.parents (user_id);
create index if not exists presences_eleve_id_idx  on public.presences (eleve_id);
create index if not exists resultats_eleve_id_idx  on public.resultats (eleve_id);


-- ============================================================
-- 12. TABLEAU D'HONNEUR HEBDOMADAIRE + « رسائلي » (31/10/2026)
-- ============================================================
-- Principe :
--  * progression_journal : chaque progrès (étoiles gagnées, examen réussi) est noté avec sa date
--    → on peut compter « les 7 derniers jours ». Personne n'y a accès par l'API sauf l'administrateur.
--  * tableau_honneur() : les 3 premiers de chaque niveau (prénom + initiale du nom + chiffres), rien d'autre.
--    Appelable sans connexion (page d'accueil) ; ne montre jamais email, téléphone, nom complet.
--  * messages : messages personnels de l'élève (« رسائلي »), en lecture seule pour lui.
--    Écriture uniquement par les fonctions ci-dessous (security definer).

-- 12.1 Journal des progrès
create table if not exists public.progression_journal (
    id         bigint generated always as identity primary key,
    user_id    uuid not null references auth.users (id) on delete cascade,
    lecon      text not null,
    d_etoiles  int  not null default 0,
    d_lecons   int  not null default 0,
    cree_le    timestamptz not null default now()
);
create index if not exists progression_journal_date_idx on public.progression_journal (cree_le desc);
create index if not exists progression_journal_user_idx on public.progression_journal (user_id, cree_le desc);
alter table public.progression_journal enable row level security;
-- aucun accès par l'API (ni élèves, ni anonymes) : seules les fonctions security definer ci-dessous le lisent
revoke all on public.progression_journal from anon, authenticated;

create or replace function prive.noter_progres()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
    anc int := 0;
    nou int := 0;
    dl  int := 0;
begin
    select coalesce(sum(x), 0) into nou from unnest(new.etoiles) as x;
    if tg_op = 'UPDATE' then
        select coalesce(sum(x), 0) into anc from unnest(old.etoiles) as x;
    end if;
    if new.examen_score is not null and (tg_op = 'INSERT' or old.examen_score is null) then
        dl := 1;
    end if;
    if nou > anc or dl > 0 then
        insert into public.progression_journal (user_id, lecon, d_etoiles, d_lecons)
        values (new.user_id, new.lecon, greatest(nou - anc, 0), dl);
    end if;
    return new;
exception when others then
    -- le journal ne doit JAMAIS empêcher un élève d'enregistrer sa progression
    return new;
end;
$$;

drop trigger if exists progression_noter on public.progression;
create trigger progression_noter
    after insert or update on public.progression
    for each row execute function prive.noter_progres();

-- 12.2 Classement des 7 derniers jours (interne : contient user_id)
--      Tri : leçons réussies, puis étoiles, puis pourcentage d'avancement global du niveau.
create or replace function prive.classement_semaine()
returns table (user_id uuid, niveau text, rang int, prenom text, initiale text, lecons int, etoiles int, pct int)
language sql
stable
security definer
set search_path = ''
as $$
    with sem as (
        select j.user_id, sum(j.d_lecons)::int as lecons, sum(j.d_etoiles)::int as etoiles
          from public.progression_journal j
         where j.cree_le >= now() - interval '7 days'
         group by j.user_id
        having sum(j.d_lecons) > 0 or sum(j.d_etoiles) > 0
    ),
    nb as (
        select pa.niveau, sum(array_length(pa.lecons, 1))::int as total
          from public.parties pa
         group by pa.niveau
    ),
    av as (
        select p.user_id,
               sum(((cardinality(array_remove(p.etoiles, 0))
                     + case when p.examen_score is not null then 1 else 0 end)::numeric)
                   / (coalesce(array_length(p.etoiles, 1), 0) + 1)) as somme
          from public.progression p
         group by p.user_id
    ),
    fiche as (
        select distinct on (e.user_id) e.user_id, e.prenom, e.nom, e.classe, e.statut
          from public.eleves e
         where e.user_id is not null
         order by e.user_id, e.id
    ),
    base as (
        select s.user_id, f.classe as niveau, f.prenom, left(btrim(f.nom), 1) as initiale,
               s.lecons, s.etoiles,
               coalesce(least(100, round(100 * a.somme / nullif(n.total, 0))), 0)::int as pct
          from sem s
          join fiche f on f.user_id = s.user_id
          join auth.users u on u.id = s.user_id
          left join av a on a.user_id = s.user_id
          left join nb n on n.niveau = f.classe
         where f.statut is distinct from 'archive'
           and coalesce(btrim(f.prenom), '') <> ''
           and coalesce(btrim(f.classe), '') <> ''
           and lower(coalesce(u.email, '')) <> 'faycel.khlifiii@gmail.com'
    ),
    cl as (
        select b.*,
               row_number() over (partition by b.niveau
                                  order by b.lecons desc, b.etoiles desc, b.pct desc, b.prenom) as rang
          from base b
    )
    select c.user_id, c.niveau, c.rang::int, c.prenom, c.initiale, c.lecons, c.etoiles, c.pct
      from cl c
     where c.rang <= 3
     order by c.niveau, c.rang;
$$;
revoke all on function prive.classement_semaine() from public, anon, authenticated;

-- 12.3 Version publique : sans user_id, appelable par tout le monde
create or replace function public.tableau_honneur()
returns table (niveau text, rang int, prenom text, initiale text, lecons int, etoiles int, pct int)
language sql
stable
security definer
set search_path = ''
as $$
    select c.niveau, c.rang, c.prenom, c.initiale, c.lecons, c.etoiles, c.pct
      from prive.classement_semaine() c
     order by c.niveau, c.rang;
$$;
revoke all on function public.tableau_honneur() from public;
grant execute on function public.tableau_honneur() to anon, authenticated;

-- 12.4 « رسائلي » : messages personnels de l'élève
create table if not exists public.messages (
    id       bigint generated always as identity primary key,
    user_id  uuid not null references auth.users (id) on delete cascade,
    type     text not null default 'prof',      -- 'honneur' | 'certificat' | 'prof'
    titre    text not null,
    texte    text not null,
    cle      text,                              -- évite les doublons (ex. 'honneur-2026-S44')
    lu       boolean not null default false,
    cree_le  timestamptz not null default now(),
    unique (user_id, cle)
);
create index if not exists messages_user_idx on public.messages (user_id, cree_le desc);
alter table public.messages enable row level security;
drop policy if exists lecture_perso on public.messages;
create policy lecture_perso on public.messages for select to authenticated
    using (user_id = auth.uid() or public.is_admin());
revoke all on public.messages from anon, authenticated;
grant select on public.messages to authenticated;   -- lecture seule (policy lecture_perso)

-- Marquer tous mes messages comme lus
create or replace function public.marquer_messages_lus()
returns void
language sql
security definer
set search_path = ''
as $$
    update public.messages set lu = true where user_id = auth.uid() and not lu;
$$;
revoke all on function public.marquer_messages_lus() from public, anon;
grant execute on function public.marquer_messages_lus() to authenticated;

-- Message de félicitations hebdomadaire : créé quand l'élève ouvre son espace et se trouve dans le top 3
-- (un seul message par semaine ISO). On garde seulement les 30 derniers messages de chaque élève.
create or replace function public.generer_mes_messages()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
    uid   uuid := auth.uid();
    h     record;
    cle_s text;
    v     int;
    ti    text;
    tx    text;
begin
    if uid is null then
        return;
    end if;

    cle_s := 'honneur-' || to_char(now() at time zone 'Africa/Tunis', 'IYYY"-S"IW');

    select c.* into h from prive.classement_semaine() c where c.user_id = uid and c.rang <= 3;
    if found then
        v := abs(hashtext(uid::text || cle_s)) % 3;
        if h.rang = 1 then
            ti := '🥇 المرتبة الأولى هذا الأسبوع';
            tx := (array[
                'مبروك يا ' || h.prenom || '! حلّ اسمك في المرتبة الأولى بين تلاميذ ' || h.niveau || ' هذا الأسبوع، وهذه ثمرة جدّ واجتهاد. هذا الإيقاع الجميل يستحقّ أن يستمرّ. 🌟',
                'ما شاء الله يا ' || h.prenom || '! تصدّر اسمك لوحة الشرف في ' || h.niveau || ' هذا الأسبوع. فخور بما تحقّق، وننتظر منك المزيد. 💪',
                'تحيّة إكبار يا ' || h.prenom || '! المرتبة الأولى في ' || h.niveau || ' لم تأتِ صدفة، بل جاءت من تمارين كثيرة وصبر طويل. بالتوفيق دائمًا. 🏆'
            ])[v + 1];
        elsif h.rang = 2 then
            ti := '🥈 المرتبة الثانية هذا الأسبوع';
            tx := (array[
                'مبروك يا ' || h.prenom || '! حلّ اسمك في المرتبة الثانية في ' || h.niveau || ' هذا الأسبوع، والقمّة قريبة منك. درس واحد إضافي قد يغيّر الترتيب. 🚀',
                'عمل رائع يا ' || h.prenom || '! جاء اسمك ثانيًا في ' || h.niveau || ' هذا الأسبوع. الاستمرار هو سرّ التقدّم، والمرتبة الأولى في المتناول. ✨',
                'تهانينا يا ' || h.prenom || '! المرتبة الثانية في ' || h.niveau || ' إنجاز يستحقّ الاحتفاء، والمجال مفتوح للتقدّم أكثر. 💪'
            ])[v + 1];
        else
            ti := '🥉 المرتبة الثالثة هذا الأسبوع';
            tx := (array[
                'مبروك يا ' || h.prenom || '! دخل اسمك المراتب الثلاث الأولى في ' || h.niveau || ' هذا الأسبوع. بداية قويّة، والأسبوع القادم فرصة جديدة للصعود. 🌟',
                'عمل جميل يا ' || h.prenom || '! المرتبة الثالثة في ' || h.niveau || ' هذا الأسبوع ثمرة مثابرة تستحقّ التقدير، وكل درس جديد يقرّبك من الصدارة. 🚀',
                'تهانينا يا ' || h.prenom || '! أنت ضمن أفضل ثلاثة تلاميذ في ' || h.niveau || ' هذا الأسبوع. الاستمرار على هذا النهج سيصنع الفرق. 👏'
            ])[v + 1];
        end if;

        insert into public.messages (user_id, type, titre, texte, cle)
        values (uid, 'honneur', ti, tx || E'\n— الأستاذ فيصل', cle_s)
        on conflict (user_id, cle) do nothing;
    end if;

    delete from public.messages m
     where m.user_id = uid
       and m.id not in (select m2.id from public.messages m2
                         where m2.user_id = uid
                         order by m2.cree_le desc, m2.id desc
                         limit 30);
end;
$$;
revoke all on function public.generer_mes_messages() from public, anon;
grant execute on function public.generer_mes_messages() to authenticated;

-- Message automatique quand un certificat est délivré
create or replace function prive.message_certificat()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
    insert into public.messages (user_id, type, titre, texte, cle)
    values (new.user_id, 'certificat', '🎓 شهادة جديدة في رصيدك',
            'مبروك! اكتملت دروس « ' || new.titre || ' » وصدرت شهادتك باسمك. يمكنك عرضها وتحميلها من « دروسي التفاعلية ». 🎉' || E'\n— الأستاذ فيصل',
            'certificat-' || new.numero)
    on conflict (user_id, cle) do nothing;
    return new;
exception when others then
    -- le message ne doit JAMAIS empêcher la délivrance d'un certificat
    return new;
end;
$$;
drop trigger if exists certificats_message on public.certificats;
create trigger certificats_message
    after insert on public.certificats
    for each row execute function prive.message_certificat();

-- Message personnel de l'administrateur à un élève
create or replace function public.envoyer_message(p_user uuid, p_titre text, p_texte text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
    if not public.is_admin() then
        raise exception 'Réservé à l''administrateur';
    end if;
    if coalesce(btrim(p_texte), '') = '' then
        raise exception 'Message vide';
    end if;
    insert into public.messages (user_id, type, titre, texte)
    values (p_user, 'prof', left(coalesce(nullif(btrim(p_titre), ''), '💌 رسالة من الأستاذ فيصل'), 120), left(btrim(p_texte), 1000));
end;
$$;
revoke all on function public.envoyer_message(uuid, text, text) from public, anon;
grant execute on function public.envoyer_message(uuid, text, text) to authenticated;

-- 12.5 Amorçage unique (31/10/2026) : reprend l'activité des 7 derniers jours depuis la table progression,
--      pour que le tableau d'honneur ne démarre pas vide. Les leçons réussies sont exactes (examen_le) ;
--      les étoiles sont approximatives (toutes les étoiles des leçons touchées pendant la semaine).
--      Ne fait rien si le journal contient déjà des lignes.
insert into public.progression_journal (user_id, lecon, d_etoiles, d_lecons, cree_le)
select p.user_id, p.lecon,
       coalesce((select sum(x) from unnest(p.etoiles) as x), 0)::int,
       case when p.examen_score is not null and coalesce(p.examen_le, p.updated_at) >= now() - interval '7 days' then 1 else 0 end,
       p.updated_at
  from public.progression p
 where p.updated_at >= now() - interval '7 days'
   and not exists (select 1 from public.progression_journal);

-- 13. Stockage privé des fichiers (02/11/2026) : séries / corrections PDF et photos de documents.
--     Plus aucune adresse publique : le site crée un lien temporaire (10 min) au clic (createSignedUrl).
--     Lecture : administrateur, ou compte connecté pour qui la ligne `documents` correspondante est visible
--     (la policy documents_lecture filtre déjà par niveau et par statut « publie »).
--     Le chemin d'un PDF du site est `documents.lien` (ex. series/7e-serie3-enonce.pdf) ; celui d'une photo
--     envoyée par l'administrateur est `fichiers[].chemin`.
update storage.buckets set public = false where id = 'documents';

drop policy if exists documents_lecture_fichiers on storage.objects;
create policy documents_lecture_fichiers on storage.objects
    for select to authenticated
    using (
        bucket_id = 'documents'
        and (
            (select public.is_admin())
            or exists (
                select 1 from public.documents d
                where d.lien = storage.objects.name
                   or d.fichiers @> jsonb_build_array(jsonb_build_object('chemin', storage.objects.name))
            )
        )
    );

-- 14. Leçons interactives privées (02/11/2026) : le contenu des leçons (réponses comprises) est dans le stockage privé
--     « lecons » (objets lecons/<f>.js). Lu par `storage.download()` : compte connecté seulement, et seulement le niveau
--     de l'élève (préfixe du fichier : 7- = 7 أساسي, 9- = 9 أساسي, 1- = 1 ثانوي, sans préfixe = 8 أساسي) ; administrateur : tout.
create or replace function prive.niveau_de_lecon(nom text)
returns text
language sql
immutable
set search_path = ''
as $$
    select case
        when nom like 'lecons/7-%' then '7 أساسي'
        when nom like 'lecons/9-%' then '9 أساسي'
        when nom like 'lecons/1-%' then '1 ثانوي'
        else '8 أساسي'
    end;
$$;
grant execute on function prive.niveau_de_lecon(text) to authenticated;

insert into storage.buckets (id, name, public) values ('lecons', 'lecons', false)
on conflict (id) do update set public = false;

drop policy if exists lecons_lecture on storage.objects;
create policy lecons_lecture on storage.objects
    for select to authenticated
    using (
        bucket_id = 'lecons'
        and (
            (select public.is_admin())
            or prive.niveau_de_lecon(name) = any (((select prive.niveaux_autorises()))::text[])
        )
    );
create policy lecons_admin_envoi on storage.objects for insert to authenticated
    with check (bucket_id = 'lecons' and (select public.is_admin()));
create policy lecons_admin_modif on storage.objects for update to authenticated
    using (bucket_id = 'lecons' and (select public.is_admin()));
create policy lecons_admin_retrait on storage.objects for delete to authenticated
    using (bucket_id = 'lecons' and (select public.is_admin()));

-- =================================================
-- 15. QCM PAR NIVEAU (02/11/2026) : 2 séries de 50 questions par niveau
--     (avant le devoir de contrôle n°2 / avant le devoir de synthèse n°1), corrigées côté base.
--     Les questions (avec la bonne réponse) ne sont JAMAIS lisibles directement : seulement par les fonctions ci-dessous.
-- =================================================
create table if not exists public.qcm_questions (
    id          text primary key,                      -- ex. 'q7dc2-01'
    niveau      text not null,                         -- '7 أساسي', '8 أساسي', '9 أساسي', '1 ثانوي'
    serie       text not null check (serie in ('dc2', 'ds1')),
    ordre       int  not null,                         -- 1..100 dans le niveau (dc2 puis ds1)
    partie      text,                                  -- 'algebre' | 'geometrie'
    lecon       text,
    enonce      text not null,
    options     jsonb not null,                        -- 4 propositions
    bonne       int  not null check (bonne between 0 and 3),
    explication text not null,
    unique (niveau, ordre)
);
create table if not exists public.qcm_reponses (
    user_id    uuid not null default auth.uid() references auth.users (id) on delete cascade,
    qid        text not null references public.qcm_questions (id) on delete cascade,
    choix      int  not null check (choix between 0 and 3),
    juste      boolean not null,
    repondu_le timestamptz not null default now(),
    primary key (user_id, qid)
);
alter table public.qcm_questions enable row level security;
alter table public.qcm_reponses  enable row level security;

-- questions : lecture/écriture directe réservée à l'administrateur
create policy qcm_questions_admin_select on public.qcm_questions for select to authenticated using ((select public.is_admin()));
create policy qcm_questions_admin_insert on public.qcm_questions for insert to authenticated with check ((select public.is_admin()));
create policy qcm_questions_admin_update on public.qcm_questions for update to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));
create policy qcm_questions_admin_delete on public.qcm_questions for delete to authenticated using ((select public.is_admin()));
-- réponses : l'élève lit les siennes (l'écriture passe seulement par qcm_repondre), le parent lit celles de ses enfants
create policy qcm_reponses_lecture on public.qcm_reponses for select to authenticated using (
    user_id = (select auth.uid()) or (select public.is_admin())
    or user_id in (select e.user_id from public.eleves e join public.parents p on p.id = e.parent_id where p.user_id = (select auth.uid())));
revoke insert, update, delete on public.qcm_reponses from anon, authenticated;
revoke all on public.qcm_questions, public.qcm_reponses from anon;
create index if not exists qcm_reponses_qid_idx on public.qcm_reponses (qid);

-- niveau de l'utilisateur connecté (l'administrateur peut forcer un niveau pour tester)
create or replace function prive.qcm_niveau(p_niveau text)
returns text language plpgsql stable security definer set search_path = '' as $$
declare uid uuid := auth.uid(); n text;
begin
    if uid is null then raise exception 'Non connecté'; end if;
    if public.is_admin() and coalesce(p_niveau, '') <> '' then return p_niveau; end if;
    select e.classe into n from public.eleves e
     where e.user_id = uid and e.statut is distinct from 'archive' and coalesce(e.classe, '') <> '' order by e.id limit 1;
    if n is null then raise exception 'Niveau inconnu'; end if;
    return n;
end $$;
revoke all on function prive.qcm_niveau(text) from public, anon;
grant execute on function prive.qcm_niveau(text) to authenticated;

-- Liste des questions du niveau, SANS la bonne réponse (sauf pour celles déjà répondues)
create or replace function public.qcm_charger(p_niveau text default null)
returns json language plpgsql security definer set search_path = '' as $$
declare uid uuid := auth.uid(); niv text := prive.qcm_niveau(p_niveau);
begin
    return json_build_object('niveau', niv, 'questions', coalesce((
        select json_agg(
            jsonb_build_object('id', q.id, 'ordre', q.ordre, 'serie', q.serie, 'partie', q.partie, 'lecon', q.lecon,
                               'enonce', q.enonce, 'options', q.options)
            || case when r.qid is not null
                    then jsonb_build_object('choix', r.choix, 'juste', r.juste, 'bonne', q.bonne, 'explication', q.explication)
                    else '{}'::jsonb end
            order by q.ordre)
        from public.qcm_questions q
        left join public.qcm_reponses r on r.qid = q.id and r.user_id = uid
        where q.niveau = niv), '[]'::json));
end $$;
revoke all on function public.qcm_charger(text) from public, anon;
grant execute on function public.qcm_charger(text) to authenticated;

-- Répondre : une seule réponse par question, et seulement après avoir répondu à la précédente
create or replace function public.qcm_repondre(p_qid text, p_choix int, p_niveau text default null)
returns json language plpgsql security definer set search_path = '' as $$
declare uid uuid := auth.uid(); niv text := prive.qcm_niveau(p_niveau); q public.qcm_questions; r public.qcm_reponses; ok boolean;
begin
    if p_choix is null or p_choix < 0 or p_choix > 3 then raise exception 'Choix invalide'; end if;
    select * into q from public.qcm_questions where id = p_qid and niveau = niv;
    if not found then raise exception 'Question inconnue'; end if;
    select * into r from public.qcm_reponses where user_id = uid and qid = q.id;
    if found then
        return json_build_object('juste', r.juste, 'choix', r.choix, 'bonne', q.bonne, 'explication', q.explication);
    end if;
    if q.ordre > 1 and not exists (
        select 1 from public.qcm_questions p join public.qcm_reponses x on x.qid = p.id and x.user_id = uid
         where p.niveau = niv and p.ordre = q.ordre - 1) then
        raise exception 'Réponds d''abord à la question précédente';
    end if;
    ok := (p_choix = q.bonne);
    insert into public.qcm_reponses (user_id, qid, choix, juste) values (uid, q.id, p_choix, ok);
    return json_build_object('juste', ok, 'choix', p_choix, 'bonne', q.bonne, 'explication', q.explication);
end $$;
revoke all on function public.qcm_repondre(text, int, text) from public, anon;
grant execute on function public.qcm_repondre(text, int, text) to authenticated;

-- Certificat : après avoir répondu aux 100 questions du niveau (le score est la note)
create or replace function public.qcm_certificat(p_niveau text default null)
returns json language plpgsql security definer set search_path = '' as $$
declare uid uuid := auth.uid(); niv text := prive.qcm_niveau(p_niveau); code text := 'qcm-' || split_part(niv, ' ', 1);
        c public.certificats; e public.eleves; nom text; total int; faites int; bonnes int;
begin
    select * into c from public.certificats where user_id = uid and lecon = code;
    if found then return row_to_json(c); end if;
    select count(*) into total from public.qcm_questions where niveau = niv;
    select count(*), count(*) filter (where r.juste) into faites, bonnes
      from public.qcm_questions q join public.qcm_reponses r on r.qid = q.id and r.user_id = uid where q.niveau = niv;
    if total = 0 or faites < total then raise exception 'Toutes les questions ne sont pas encore traitées'; end if;
    select * into e from public.eleves where user_id = uid and statut is distinct from 'archive' order by id limit 1;
    nom := trim(coalesce(e.prenom, '') || ' ' || coalesce(e.nom, ''));
    if nom = '' then
        select trim(coalesce(raw_user_meta_data ->> 'full_name', raw_user_meta_data ->> 'nom', '')) into nom from auth.users where id = uid;
        nom := regexp_replace(coalesce(nom, ''), '[<>"`]', '', 'g');
    end if;
    if coalesce(nom, '') = '' then nom := 'تلميذ(ة) Profaycel'; end if;
    insert into public.certificats (numero, user_id, lecon, titre, detail, nom_complet, niveau, score, total)
    values ('PF-' || to_char(now(), 'YYYY') || '-' || lpad(nextval('public.certificat_seq')::text, 4, '0')
                || '-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6)),
            uid, code, 'تدريبات QCM', total || ' سؤالا في الجبر والهندسة', nom, niv, bonnes, total)
    returning * into c;
    return row_to_json(c);
end $$;
revoke all on function public.qcm_certificat(text) from public, anon;
grant execute on function public.qcm_certificat(text) to authenticated;

-- Administrateur : importer / mettre à jour les questions (page qcm-admin.html)
create or replace function public.qcm_importer(p_data jsonb)
returns int language plpgsql security definer set search_path = '' as $$
declare n int;
begin
    if not public.is_admin() then raise exception 'Réservé à l''administrateur'; end if;
    insert into public.qcm_questions (id, niveau, serie, ordre, partie, lecon, enonce, options, bonne, explication)
    select x.id, x.niveau, x.serie, x.ordre, x.partie, x.lecon, x.enonce, x.options, x.bonne, x.explication
      from jsonb_to_recordset(p_data) as x(id text, niveau text, serie text, ordre int, partie text, lecon text,
                                           enonce text, options jsonb, bonne int, explication text)
    on conflict (id) do update set niveau = excluded.niveau, serie = excluded.serie, ordre = excluded.ordre,
        partie = excluded.partie, lecon = excluded.lecon, enonce = excluded.enonce, options = excluded.options,
        bonne = excluded.bonne, explication = excluded.explication;
    get diagnostics n = row_count;
    return n;
end $$;
revoke all on function public.qcm_importer(jsonb) from public, anon;
grant execute on function public.qcm_importer(jsonb) to authenticated;

-- Administrateur : suivi des élèves (réponses données / justes)
create or replace function public.qcm_suivi()
returns table (user_id uuid, prenom text, nom text, niveau text, repondues int, justes int, derniere timestamptz)
language plpgsql security definer set search_path = '' as $$
begin
    if not public.is_admin() then raise exception 'Réservé à l''administrateur'; end if;
    return query
    select e.user_id, e.prenom, e.nom, e.classe, count(r.qid)::int, (count(r.qid) filter (where r.juste))::int, max(r.repondu_le)
      from public.eleves e join public.qcm_reponses r on r.user_id = e.user_id
     where e.statut is distinct from 'archive'
     group by e.user_id, e.prenom, e.nom, e.classe order by max(r.repondu_le) desc;
end $$;
revoke all on function public.qcm_suivi() from public, anon;
grant execute on function public.qcm_suivi() to authenticated;

-- =================================================
-- 16. AVIS SUR LE SITE (13/11/2026) : note de 1 à 5 étoiles donnée par chaque élève
--     Une note par élève (modifiable). Aucun accès direct à la table : tout passe par les fonctions.
--     Le pourcentage « satisfaits » = notes de 4 et 5 étoiles. Les statistiques ne sont visibles
--     qu'après avoir donné sa note (et toujours pour l'administrateur). La note de l'administrateur
--     n'est jamais enregistrée (il peut tester sans fausser les chiffres).
-- =================================================

create table if not exists public.avis_site (
    user_id    uuid primary key references auth.users (id) on delete cascade,
    etoiles    smallint not null check (etoiles between 1 and 5),
    cree_le    timestamptz not null default now(),
    modifie_le timestamptz not null default now()
);
alter table public.avis_site enable row level security;
revoke all on public.avis_site from anon, authenticated;

-- Statistiques globales (interne, ne renvoie jamais d'identité)
create or replace function prive.avis_stats()
returns json
language sql
stable
security definer
set search_path = ''
as $$
    select json_build_object(
        'total', count(*)::int,
        'moyenne', coalesce(round(avg(a.etoiles)::numeric, 1), 0),
        'pct', case when count(*) = 0 then 0
                    else round(100.0 * count(*) filter (where a.etoiles >= 4) / count(*))::int end,
        'repartition', json_build_array(
            (count(*) filter (where a.etoiles = 1))::int,
            (count(*) filter (where a.etoiles = 2))::int,
            (count(*) filter (where a.etoiles = 3))::int,
            (count(*) filter (where a.etoiles = 4))::int,
            (count(*) filter (where a.etoiles = 5))::int)
    )
    from public.avis_site a
    join auth.users u on u.id = a.user_id
    where lower(coalesce(u.email, '')) <> 'faycel.khlifiii@gmail.com';
$$;
revoke all on function prive.avis_stats() from public, anon, authenticated;

-- L'élève donne (ou change) sa note, puis reçoit les statistiques
create or replace function public.donner_avis_site(p_etoiles int)
returns json
language plpgsql
security definer
set search_path = ''
as $$
declare
    uid uuid := auth.uid();
begin
    if uid is null then raise exception 'Connexion requise'; end if;
    if p_etoiles is null or p_etoiles < 1 or p_etoiles > 5 then raise exception 'Note invalide'; end if;
    if not public.is_admin() then
        if not exists (select 1 from public.eleves e where e.user_id = uid and e.statut is distinct from 'archive') then
            raise exception 'Réservé aux élèves';
        end if;
        insert into public.avis_site (user_id, etoiles)
        values (uid, p_etoiles)
        on conflict (user_id) do update set etoiles = excluded.etoiles, modifie_le = now();
    end if;
    return json_build_object('etoiles', p_etoiles, 'stats', prive.avis_stats());
end $$;
revoke all on function public.donner_avis_site(int) from public, anon;
grant execute on function public.donner_avis_site(int) to authenticated;

-- Ma note actuelle (et les statistiques seulement si j'ai déjà noté ; toujours pour l'administrateur)
create or replace function public.mon_avis_site()
returns json
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
    uid uuid := auth.uid();
    n smallint;
begin
    if uid is null then return json_build_object('etoiles', null); end if;
    if public.is_admin() then
        return json_build_object('etoiles', null, 'stats', prive.avis_stats());
    end if;
    select a.etoiles into n from public.avis_site a where a.user_id = uid;
    if n is null then return json_build_object('etoiles', null); end if;
    return json_build_object('etoiles', n, 'stats', prive.avis_stats());
end $$;
revoke all on function public.mon_avis_site() from public, anon;
grant execute on function public.mon_avis_site() to authenticated;

-- =================================================
-- 17. QCM DE FRANÇAIS (13/11/2026) : le même système de QCM, avec une colonne « matière »
--     ('maths' par défaut, 'francais'). Séries françaises : dc1 (avant le devoir de contrôle n°1) puis ds1 (avant le devoir de synthèse n°1).
--     Les anciens appels (sans matière) continuent de fonctionner : ils lisent les maths.
alter table public.qcm_questions add column if not exists matiere text not null default 'maths';
alter table public.qcm_questions drop constraint if exists qcm_questions_matiere_check;
alter table public.qcm_questions add constraint qcm_questions_matiere_check check (matiere in ('maths', 'francais'));
alter table public.qcm_questions drop constraint if exists qcm_questions_serie_check;
alter table public.qcm_questions add constraint qcm_questions_serie_check check (serie in ('dc1', 'dc2', 'ds1'));
alter table public.qcm_questions drop constraint if exists qcm_questions_niveau_ordre_key;
alter table public.qcm_questions drop constraint if exists qcm_questions_niveau_matiere_ordre_key;
alter table public.qcm_questions add constraint qcm_questions_niveau_matiere_ordre_key unique (niveau, matiere, ordre);

drop function if exists public.qcm_charger(text);
create or replace function public.qcm_charger(p_niveau text default null, p_matiere text default 'maths')
returns json language plpgsql security definer set search_path = '' as $$
declare uid uuid := auth.uid(); niv text := prive.qcm_niveau(p_niveau); mat text := coalesce(nullif(p_matiere, ''), 'maths');
begin
    return json_build_object('niveau', niv, 'matiere', mat, 'questions', coalesce((
        select json_agg(
            jsonb_build_object('id', q.id, 'ordre', q.ordre, 'serie', q.serie, 'partie', q.partie, 'lecon', q.lecon,
                               'enonce', q.enonce, 'options', q.options)
            || case when r.qid is not null
                    then jsonb_build_object('choix', r.choix, 'juste', r.juste, 'bonne', q.bonne, 'explication', q.explication)
                    else '{}'::jsonb end
            order by q.ordre)
        from public.qcm_questions q
        left join public.qcm_reponses r on r.qid = q.id and r.user_id = uid
        where q.niveau = niv and q.matiere = mat), '[]'::json));
end $$;
revoke all on function public.qcm_charger(text, text) from public, anon;
grant execute on function public.qcm_charger(text, text) to authenticated;

create or replace function public.qcm_repondre(p_qid text, p_choix int, p_niveau text default null)
returns json language plpgsql security definer set search_path = '' as $$
declare uid uuid := auth.uid(); niv text := prive.qcm_niveau(p_niveau); q public.qcm_questions; r public.qcm_reponses; ok boolean;
begin
    if p_choix is null or p_choix < 0 or p_choix > 3 then raise exception 'Choix invalide'; end if;
    select * into q from public.qcm_questions where id = p_qid and niveau = niv;
    if not found then raise exception 'Question inconnue'; end if;
    select * into r from public.qcm_reponses where user_id = uid and qid = q.id;
    if found then
        return json_build_object('juste', r.juste, 'choix', r.choix, 'bonne', q.bonne, 'explication', q.explication);
    end if;
    if q.ordre > 1 and not exists (
        select 1 from public.qcm_questions p join public.qcm_reponses x on x.qid = p.id and x.user_id = uid
         where p.niveau = niv and p.matiere = q.matiere and p.ordre = q.ordre - 1) then
        raise exception 'Réponds d''abord à la question précédente';
    end if;
    ok := (p_choix = q.bonne);
    insert into public.qcm_reponses (user_id, qid, choix, juste) values (uid, q.id, p_choix, ok);
    return json_build_object('juste', ok, 'choix', p_choix, 'bonne', q.bonne, 'explication', q.explication);
end $$;
revoke all on function public.qcm_repondre(text, int, text) from public, anon;
grant execute on function public.qcm_repondre(text, int, text) to authenticated;

drop function if exists public.qcm_certificat(text);
create or replace function public.qcm_certificat(p_niveau text default null, p_matiere text default 'maths')
returns json language plpgsql security definer set search_path = '' as $$
declare uid uuid := auth.uid(); niv text := prive.qcm_niveau(p_niveau); mat text := coalesce(nullif(p_matiere, ''), 'maths');
        code text; c public.certificats; e public.eleves; nom text; total int; faites int; bonnes int;
begin
    code := case when mat = 'francais' then 'qcm-fr-' else 'qcm-' end || split_part(niv, ' ', 1);
    select * into c from public.certificats where user_id = uid and lecon = code;
    if found then return row_to_json(c); end if;
    select count(*) into total from public.qcm_questions where niveau = niv and matiere = mat;
    select count(*), count(*) filter (where r.juste) into faites, bonnes
      from public.qcm_questions q join public.qcm_reponses r on r.qid = q.id and r.user_id = uid where q.niveau = niv and q.matiere = mat;
    if total = 0 or faites < total then raise exception 'Toutes les questions ne sont pas encore traitées'; end if;
    select * into e from public.eleves where user_id = uid and statut is distinct from 'archive' order by id limit 1;
    nom := trim(coalesce(e.prenom, '') || ' ' || coalesce(e.nom, ''));
    if nom = '' then
        select trim(coalesce(raw_user_meta_data ->> 'full_name', raw_user_meta_data ->> 'nom', '')) into nom from auth.users where id = uid;
        nom := regexp_replace(coalesce(nom, ''), '[<>"`]', '', 'g');
    end if;
    if coalesce(nom, '') = '' then nom := 'تلميذ(ة) Profaycel'; end if;
    insert into public.certificats (numero, user_id, lecon, titre, detail, nom_complet, niveau, score, total)
    values ('PF-' || to_char(now(), 'YYYY') || '-' || lpad(nextval('public.certificat_seq')::text, 4, '0')
                || '-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6)),
            uid, code,
            case when mat = 'francais' then 'تدريبات QCM الفرنسية' else 'تدريبات QCM' end,
            case when mat = 'francais' then total || ' سؤالا في اللغة الفرنسية' else total || ' سؤالا في الجبر والهندسة' end,
            nom, niv, bonnes, total)
    returning * into c;
    return row_to_json(c);
end $$;
revoke all on function public.qcm_certificat(text, text) from public, anon;
grant execute on function public.qcm_certificat(text, text) to authenticated;

create or replace function public.qcm_importer(p_data jsonb)
returns int language plpgsql security definer set search_path = '' as $$
declare n int;
begin
    if not public.is_admin() then raise exception 'Réservé à l''administrateur'; end if;
    insert into public.qcm_questions (id, niveau, matiere, serie, ordre, partie, lecon, enonce, options, bonne, explication)
    select x.id, x.niveau, coalesce(x.matiere, 'maths'), x.serie, x.ordre, x.partie, x.lecon, x.enonce, x.options, x.bonne, x.explication
      from jsonb_to_recordset(p_data) as x(id text, niveau text, matiere text, serie text, ordre int, partie text, lecon text,
                                           enonce text, options jsonb, bonne int, explication text)
    on conflict (id) do update set niveau = excluded.niveau, matiere = excluded.matiere, serie = excluded.serie, ordre = excluded.ordre,
        partie = excluded.partie, lecon = excluded.lecon, enonce = excluded.enonce, options = excluded.options,
        bonne = excluded.bonne, explication = excluded.explication;
    get diagnostics n = row_count;
    return n;
end $$;
revoke all on function public.qcm_importer(jsonb) from public, anon;
grant execute on function public.qcm_importer(jsonb) to authenticated;

drop function if exists public.qcm_suivi();
create or replace function public.qcm_suivi()
returns table (user_id uuid, prenom text, nom text, niveau text, matiere text, repondues int, justes int, derniere timestamptz)
language plpgsql security definer set search_path = '' as $$
begin
    if not public.is_admin() then raise exception 'Réservé à l''administrateur'; end if;
    return query
    select e.user_id, e.prenom, e.nom, e.classe, q.matiere, count(r.qid)::int, (count(r.qid) filter (where r.juste))::int, max(r.repondu_le)
      from public.eleves e join public.qcm_reponses r on r.user_id = e.user_id join public.qcm_questions q on q.id = r.qid
     where e.statut is distinct from 'archive'
     group by e.user_id, e.prenom, e.nom, e.classe, q.matiere order by max(r.repondu_le) desc;
end $$;
revoke all on function public.qcm_suivi() from public, anon;
grant execute on function public.qcm_suivi() to authenticated;

-- =====================================================
-- 18. COMPTES « FAMILLE » À PLUSIEURS NIVEAUX (24/11/2026) — déjà appliqué
-- Liste blanche prive.niveaux_multiples : un même compte (ex. parent ayant un enfant en 7 et un en 8)
-- peut basculer de niveau avec la barre de niveaux.js. Tous les autres comptes : aucun effet.
-- Pour ajouter un compte : insert into prive.niveaux_multiples (user_id, niveaux) values ('<uuid>', array['7 أساسي','8 أساسي']);
-- =====================================================
create table if not exists prive.niveaux_multiples (
    user_id uuid primary key references auth.users (id) on delete cascade,
    niveaux text[] not null
);
alter table prive.niveaux_multiples enable row level security;
revoke all on prive.niveaux_multiples from public, anon, authenticated;

create or replace function public.mes_niveaux()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
    select coalesce((
        select jsonb_build_object(
            'niveaux', to_jsonb(m.niveaux),
            'actuel', (select e.classe from public.eleves e
                        where e.user_id = (select auth.uid()) and e.statut is distinct from 'archive'
                        order by e.id limit 1))
          from prive.niveaux_multiples m
         where m.user_id = (select auth.uid())
    ), '{}'::jsonb);
$$;
revoke all on function public.mes_niveaux() from public, anon;
grant execute on function public.mes_niveaux() to authenticated;

create or replace function public.changer_niveau(p_niveau text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare v text[];
begin
    select m.niveaux into v from prive.niveaux_multiples m where m.user_id = (select auth.uid());
    if v is null or not (p_niveau = any (v)) then
        raise exception 'niveau non autorisé';
    end if;
    update public.eleves set classe = p_niveau
     where user_id = (select auth.uid()) and statut is distinct from 'archive';
end;
$$;
revoke all on function public.changer_niveau(text) from public, anon;
grant execute on function public.changer_niveau(text) to authenticated;

-- =====================================================
-- 19. COMMANDES DE LIVRES « كتاب المهندس الصغير » (17/12/2026)
-- Formulaire public « اطلب الكتاب » de l'accueil (commande.js) → envoi seulement (anon / connecté) ;
-- lecture, changement de statut et suppression : administrateur (page commandes-admin.html).
-- Pas de prix (le professeur confirme par téléphone). Envoi par la poste : adresse complète obligatoire.
-- Anti-spam : 3 commandes par numéro et par jour, 40 par heure. Texte nettoyé de < > " `.
-- =====================================================
create table if not exists public.commandes_livres (
    id          bigint generated always as identity primary key,
    prenom      text not null check (char_length(btrim(prenom)) between 2 and 60),
    nom         text not null check (char_length(btrim(nom)) between 2 and 60),
    telephone   text not null check (telephone ~ '^\+?[0-9]{8,15}$'),
    gouvernorat text not null check (char_length(btrim(gouvernorat)) between 2 and 60),
    ville       text not null check (char_length(btrim(ville)) between 2 and 60),
    adresse     text not null check (char_length(btrim(adresse)) between 4 and 200),
    code_postal text not null check (code_postal ~ '^[0-9]{4}$'),
    qte_7       smallint not null default 0 check (qte_7 between 0 and 20),
    qte_8       smallint not null default 0 check (qte_8 between 0 and 20),
    qte_9       smallint not null default 0 check (qte_9 between 0 and 20),
    remarque    text check (remarque is null or char_length(remarque) <= 500),
    edition     text not null default 'T2-2027' check (edition = 'T2-2027'),
    statut      text not null default 'nouvelle' check (statut in ('nouvelle', 'confirmee', 'envoyee', 'annulee')),
    created_at  timestamptz not null default now(),
    check (qte_7 + qte_8 + qte_9 >= 1)
);

alter table public.commandes_livres enable row level security;

drop policy if exists commandes_envoi on public.commandes_livres;
create policy commandes_envoi on public.commandes_livres for insert to anon, authenticated
    with check (statut = 'nouvelle');
drop policy if exists commandes_lecture on public.commandes_livres;
create policy commandes_lecture on public.commandes_livres for select to authenticated using ((select public.is_admin()));
drop policy if exists commandes_modif on public.commandes_livres;
create policy commandes_modif on public.commandes_livres for update to authenticated
    using ((select public.is_admin())) with check ((select public.is_admin()));
drop policy if exists commandes_suppr on public.commandes_livres;
create policy commandes_suppr on public.commandes_livres for delete to authenticated using ((select public.is_admin()));

revoke all on public.commandes_livres from anon;
grant insert on public.commandes_livres to anon;
grant select, insert, update, delete on public.commandes_livres to authenticated;

create or replace function prive.controler_commande()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
    new.prenom      := regexp_replace(new.prenom,      '[<>"`]', '', 'g');
    new.nom         := regexp_replace(new.nom,         '[<>"`]', '', 'g');
    new.gouvernorat := regexp_replace(new.gouvernorat, '[<>"`]', '', 'g');
    new.ville       := regexp_replace(new.ville,       '[<>"`]', '', 'g');
    new.adresse     := regexp_replace(new.adresse,     '[<>"`]', '', 'g');
    new.remarque    := regexp_replace(new.remarque,    '[<>"`]', '', 'g');
    if tg_op = 'INSERT' then
        if (select count(*) from public.commandes_livres
             where telephone = new.telephone and created_at > now() - interval '1 day') >= 3 then
            raise exception 'Trop de commandes avec ce numéro. Réessayez demain.';
        end if;
        if (select count(*) from public.commandes_livres
             where created_at > now() - interval '1 hour') >= 40 then
            raise exception 'Trop de commandes en ce moment. Réessayez dans une heure.';
        end if;
    end if;
    return new;
end;
$$;
revoke all on function prive.controler_commande() from public, anon, authenticated;
drop trigger if exists commandes_a_controler on public.commandes_livres;
create trigger commandes_a_controler before insert or update on public.commandes_livres
    for each row execute function prive.controler_commande();

create index if not exists commandes_livres_created_idx on public.commandes_livres (created_at desc);

-- 19 bis (22/12/2026) : livre de 1ère année secondaire (2ème trimestre) — déjà appliqué
alter table public.commandes_livres add column if not exists qte_1 smallint not null default 0 check (qte_1 between 0 and 20);
alter table public.commandes_livres add constraint commandes_livres_total check (qte_7 + qte_8 + qte_9 + qte_1 >= 1);
alter table public.commandes_livres drop constraint if exists commandes_livres_check;

-- =====================================================
-- 20. LIVRES DES ÉLÈVES EN PRÉSENTIEL (23/12/2026) — déjà appliqué
-- Livre remis en main propre : date de remise et date de paiement, une ligne par élève et par édition.
-- Administrateur seulement (page livres-presentiel-admin.html). Pas de prix.
-- =====================================================
create table if not exists public.livres_presentiel (
    eleve_id   bigint not null references public.eleves(id) on delete cascade,
    edition    text not null default 'T2-2027' check (char_length(edition) between 2 and 20),
    pris_le    date,
    paye_le    date,
    created_at timestamptz not null default now(),
    primary key (eleve_id, edition)
);

alter table public.livres_presentiel enable row level security;

drop policy if exists livres_presentiel_admin on public.livres_presentiel;
create policy livres_presentiel_admin on public.livres_presentiel for all to authenticated
    using ((select public.is_admin())) with check ((select public.is_admin()));

revoke all on public.livres_presentiel from anon, authenticated;
grant select, insert, update, delete on public.livres_presentiel to authenticated;

-- =====================================================
-- 21. COMMANDES : nouveaux statuts + code de suivi public (25/12/2026) — déjà appliqué
-- Statuts : nouvelle (لم يُدرس بعد) → etudiee (تمّت الدراسة) → confirmee → envoyee → livree (livre récupéré) ;
-- injoignable (n'a pas répondu au téléphone) ; non_recue (livre non récupéré) ; annulee.
-- code_suivi : 8 caractères aléatoires (gen_random_uuid), envoyé au client par le message WhatsApp de commandes-admin.html.
-- suivi_commande(code) : public (anon), ne renvoie que le statut, la date et les quantités (jamais nom, téléphone, adresse).
-- =====================================================
alter table public.commandes_livres drop constraint if exists commandes_livres_statut_check;
alter table public.commandes_livres add constraint commandes_livres_statut_check
    check (statut in ('nouvelle', 'etudiee', 'injoignable', 'confirmee', 'envoyee', 'livree', 'non_recue', 'annulee'));

alter table public.commandes_livres add column if not exists code_suivi text not null
    default upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8));
create unique index if not exists commandes_livres_code_suivi_idx on public.commandes_livres (code_suivi);

create or replace function public.suivi_commande(p_code text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
    select jsonb_build_object(
        'statut', c.statut,
        'date', to_char(c.created_at at time zone 'Africa/Tunis', 'DD/MM/YYYY'),
        'qte_7', c.qte_7, 'qte_8', c.qte_8, 'qte_9', c.qte_9, 'qte_1', c.qte_1)
      from public.commandes_livres c
     where c.code_suivi = upper(btrim(coalesce(p_code, '')))
       and char_length(btrim(coalesce(p_code, ''))) = 8
       and c.supprimee_le is null -- colonne ajoutée en section 24
     limit 1;
$$;
revoke all on function public.suivi_commande(text) from public;
grant execute on function public.suivi_commande(text) to anon, authenticated;

-- =====================================================
-- 22. PARAMÈTRES PRIVÉS DES COMMANDES (25/12/2026) — déjà appliqué
-- Coûts de fabrication et de poste (valeurs saisies dans commandes-admin.html, jamais écrites dans le dépôt public).
-- =====================================================
create table if not exists public.commandes_parametres (
    cle text primary key check (cle ~ '^[a-z_]{2,30}$'),
    valeur numeric not null check (valeur >= 0 and valeur <= 1000)
);
alter table public.commandes_parametres enable row level security;
grant select, insert, update on public.commandes_parametres to authenticated;
create policy commandes_parametres_admin on public.commandes_parametres
    for all to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));

-- =====================================================
-- 23. COMMANDES : statut « arrivee » + code du colis (29/12/2026) — déjà appliqué
-- arrivee : colis au bureau de poste, en attente du client (ni remis, ni payé), entre envoyee et livree.
-- code_poste : code du colis de la Poste (administrateur seulement, jamais renvoyé par suivi_commande).
-- =====================================================
alter table public.commandes_livres
    drop constraint if exists commandes_livres_statut_check,
    add constraint commandes_livres_statut_check
        check (statut in ('nouvelle', 'etudiee', 'injoignable', 'confirmee', 'envoyee', 'arrivee', 'livree', 'non_recue', 'annulee')),
    add column if not exists code_poste text
        constraint commandes_livres_code_poste_check check (code_poste ~ '^[A-Z]{2}[0-9]{9}[A-Z]{2}$');

-- =====================================================
-- 24. COMMANDES : corbeille (29/12/2026) — déjà appliqué
-- supprimee_le rempli = commande supprimée, gardée dans le filtre « Supprimées » de commandes-admin.html
-- et ignorée par suivi_commande (section 21, déjà à jour).
-- =====================================================
alter table public.commandes_livres add column if not exists supprimee_le timestamptz;

-- =====================================================
-- 25. COMMANDES : livraison en voiture par le professeur (31/12/2026) — déjà appliqué
-- true = pas d'envoi par la poste (case « 🚗 » de commandes-admin.html), reste true une fois la commande livrée.
-- =====================================================
alter table public.commandes_livres add column if not exists livraison_perso boolean not null default false;

-- =====================================================
-- 26. COMMANDES : lots d'envoi (31/12/2026) — déjà appliqué
-- lot : 1, 2, 3… posé automatiquement au passage en envoyee / arrivee (même jour = même lot, sinon lot suivant),
-- effacé si la commande revient avant l'envoi, modifiable à la main. envoyee_le : vide pour les lots 1 et 2 (date inconnue).
-- =====================================================
alter table public.commandes_livres
    add column if not exists lot smallint constraint commandes_livres_lot_check check (lot between 1 and 999),
    add column if not exists envoyee_le timestamptz;

create or replace function prive.numeroter_lot()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
    if new.statut is not distinct from old.statut then return new; end if;
    if new.statut in ('envoyee', 'arrivee') and new.lot is null then
        new.envoyee_le := now();
        select c.lot into new.lot from public.commandes_livres c
         where c.lot is not null
           and (c.envoyee_le at time zone 'Africa/Tunis')::date = (now() at time zone 'Africa/Tunis')::date
         order by c.lot desc limit 1;
        if new.lot is null then
            select coalesce(max(c.lot), 0) + 1 into new.lot from public.commandes_livres c;
        end if;
    elsif new.statut in ('nouvelle', 'etudiee', 'injoignable', 'confirmee') then
        new.lot := null;
        new.envoyee_le := null;
    end if;
    return new;
end;
$$;
revoke all on function prive.numeroter_lot() from public, anon, authenticated;
drop trigger if exists commandes_lot on public.commandes_livres;
create trigger commandes_lot before update on public.commandes_livres
    for each row execute function prive.numeroter_lot();
