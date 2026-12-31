# Profaycel — plateforme du Professeur Faycel Khlifi

## Le site

- **Adresse officielle (la seule) : https://profaycel.github.io/index.html**
  Quand on parle « du site », c'est toujours de cette adresse.
- Ancienne adresse (avant le 20/10/2026) : `https://faycel018-del.github.io/profaycel/` — ne plus l'utiliser.
- Dépôt GitHub : `profaycel/profaycel.github.io` (organisation `profaycel`).
- Hébergement : GitHub Pages, publié automatiquement depuis la branche `main`
  (2–3 minutes après chaque fusion de Pull Request ; vérifier que « pages build and deployment » est terminé dans l'onglet Actions).
- Les anciennes copies Netlify (`profaycel.netlify.app`, `tranquil-swan-a4ca4c`) ont été
  supprimées : ne plus les mentionner ni y publier.
- Base de données et connexion : Supabase, projet `dmykwuyivwcprhpghbxc` (Francfort).
- Compte administrateur unique : `faycel.khlifiii@gmail.com` (aussi vérifié côté base
  par `public.is_admin()`). Le compte `faysalalkhlifi@gmail.com` est bloqué volontairement :
  ne pas le supprimer (il serait recréé à la prochaine connexion Google).

## Pages

- Public : `index.html` (accueil), `register.html`, `login.html`, `confidentialite.html`,
  `inscription-enfant.html` (demande d'inscription aux **cours privés payants à distance**, 60 DT par mois ; le formulaire
  demande aussi le gouvernorat (obligatoire) et la ville ; proposé par la carte « Cours à distance » de l'accueil (depuis le 17/12/2026) et
  par le lien « 💰 Cours payants » dans le menu du haut de chaque page publique ; bouton « ✅ Accepter » dans
  « 📩 Demandes » qui complète la fiche élève trouvée par l'email (et met `date_debut`) → table `demandes_inscription`
  (colonnes `gouvernorat`, `ville`), visible dans l'onglet « 📩 Demandes » de `eleves.html` ; un élève accepté passe dans l'onglet
  « 💰 Payants » de `eleves.html` (= élèves à distance avec `date_debut`) et sort de « 💻 À distance », qui ne garde que les inscrits libres)
  - Téléphone : bouton rouge qui clignote « S'inscrire » dans la barre du haut (`.header-cta-inscription`,
    ajouté par `script.js` quand personne n'est connecté).
  - Inscription élève : `register.html` ne demande plus ni nom ni niveau (élève) ; au premier passage dans
    `eleve.html`, l'écran « Complète ton profil » (nom + niveau, fonction `completer_profil`) s'affiche une seule fois.
  - **Inscription par Google seulement (23/11/2026)** : `register.html` n'a plus de formulaire (email / mot de passe) : un seul bouton « S'inscrire avec Google »
    (le rôle `eleve` est mémorisé dans un `select#role` caché). La connexion par email + mot de passe reste dans `login.html` (anciens comptes, parents).
  - **Déjà inscrit (23/11/2026)** : `acces.js` (index.html et register.html). Une personne connectée voit sur l'accueil un grand « فضائي » (Mon espace) à la place de « التسجيل », et `register.html` l'envoie directement dans son espace. L'appareil mémorise `localStorage` « profaycel_deja_inscrit » dès qu'une session existe :
    sans session mais avec ce repère, l'accueil propose « Se connecter » (pas d'inscription) et `script.js` cache « Inscription » / « S'inscrire » dans la barre du haut.
    La session Supabase est gardée (`persistSession`, `autoRefreshToken` explicites dans `supabase.js`).
  - **Nouveaux livres du 2ème trimestre + commande (17/12/2026)** : tout en haut de l'accueil (avant le bloc « التسجيل »), section `#livres-t2`
    (`.hm-promo` dans `home.css`) avec les couvertures `img/livre-t2-7|8|9|1.webp` (« كتاب المهندس الصغير », طبعة 2027 ; `1` = 1ère année secondaire, ajouté le 22/12/2026,
    colonne `qte_1`) et un bouton « اطلب الكتاب »
    par livre. Le bouton ouvre la fenêtre `#cmd-modal` (`commande.js`) : quantités 7/8/9, prénom, nom, téléphone, gouvernorat, ville, adresse,
    code postal, remarque (aussi ouverte directement par `index.html?commande=7|8|9` ; l'espace élève `eleve.html` montre une carte
    `#promo-livre` avec la couverture du niveau de l'élève, `livres-promo.js`, qui renvoie vers ce lien) → table `commandes_livres` (envoi seulement pour les visiteurs ; section 19 de `supabase/schema.sql`). Le professeur appelle pour confirmer. Liste et suivi (nouvelle → confirmée → envoyée / annulée) : `commandes-admin.html` (carte dans `admin.html`) ; le bouton
    « 💬 WhatsApp » d'une commande ouvre la discussion avec un message de confirmation déjà rempli (`messageConfirmation()`, texte validé par Faycel le 23/12/2026 ; depuis le 25/12/2026 il contient aussi le code de suivi et le lien `index.html?suivi=CODE#suivi`) ; boutons « 🔑 Code par WhatsApp » et « ✉️ Code par SMS » (lien `sms:`) qui envoient seulement le code de suivi et le lien (`messageSuivi()`).
  - **Statuts, argent et suivi par code (25/12/2026)** : statuts `nouvelle` → `etudiee` → `confirmee` → `envoyee` (= en route, facteur compris) → `arrivee` (29/12/2026, « Arrivée au bureau » : colis au bureau de poste, ni remis ni payé, compté « en route ») → `livree` (« Livre récupéré »), plus `injoignable` (« Pas de réponse » au téléphone), `non_recue` (« Livre non récupéré ») et `annulee`.
    `commandes-admin.html` montre le nombre de commandes sur chaque filtre et un bloc « Argent » (30 DT par livre + 3 DT de livraison par commande ; les coûts de fabrication et de poste ne sont JAMAIS écrits dans le dépôt, qui est public :
    ils sont dans la table `commandes_parametres` (`cle` = `fabrication` / `poste`, `valeur` ; administrateur seulement, section 22 de `supabase/schema.sql`), modifiables dans la page ; encaissé et bénéfice = « Livre récupéré », prévu = envoyées / à envoyer, perte = non récupérés). Côté public : 30 DT le livre + 3 DT de livraison.
    `code_poste` = code du colis de la Poste (`UP…TN`), visible seulement dans `commandes-admin.html`, jamais renvoyé par `suivi_commande`.
    **Commandes par téléphone et modification (29/12/2026)** : dans `commandes-admin.html`, « ➕ Nouvelle commande par téléphone » (le client dicte, Faycel remplit ; insérée en `nouvelle` puis passée en `confirmee`,
    car la base n'accepte que `nouvelle` à la création) et « ✏️ Modifier » sur chaque commande (même fenêtre `#cm-dialogue` ; seuls les champs changés sont envoyés, `statut` et `code_suivi` ne bougent pas).
    « 📩 SMS : livre arrivé » (commandes envoyées ou arrivées) : bureau de poste pré-rempli avec la ville, puis ouverture de l'application SMS (`messageArrivee()`) ; rien n'est envoyé automatiquement.
    « 📦 SMS: أرسلنا كتابك » (31/12/2026, commandes `envoyee` seulement) : ouvre l'application SMS avec livre, niveau(x), adresse, code de suivi et adresse du site (`messageEnvoi()`, texte exact voulu par Faycel : ne rien y ajouter) ; Faycel appuie lui-même sur Envoyer.
    « ✉️ Confirmation par SMS » (`messageConfirmationSms()`) : version courte du message WhatsApp, pour les clients sans WhatsApp.
    « 🗑️ Supprimer » remplit `supprimee_le` : la commande sort des comptes, de l'argent et du suivi public, et reste dans le filtre « Supprimées » (restaurer, ou supprimer définitivement ; section 24 de `supabase/schema.sql`).
    **Recherche (30/12/2026)** : carte « RECHERCHE » en haut de `commandes-admin.html` (`chercher()`) : nom en arabe ou en latin (orthographe approchée, par les consonnes), téléphone ou code de suivi, dans toutes les commandes quel que soit le statut (supprimées comprises) ; état affiché en grand, en une phrase sous le nom (`phrase()`, 31/12/2026), boutons repliés sous « Actions ».
    **Pas encore récupérés (30/12/2026)** : carte sous la recherche (`afficherAttente()`) : commandes `arrivee`, `envoyee`, `non_recue` ; toucher un nom ouvre le suivi public de la Poste
    (`lienPoste()` : garder http, sans www ; le serveur ne répond que depuis la Tunisie, donc une fonction Supabase ne peut pas le lire).
    **Cases en arabe (31/12/2026, demande de Faycel)** : `commandes-admin.html` est en arabe (sauf la fenêtre d'ajout / modification) et tient en cases fermées, une seule ouverte à la fois (`ouvrirCase()`) :
    الطلبات, أوصلها بنفسي, لم يتسلّموا الكتاب, كتب للتحضير, الفلوس والربح ; chaque commande est une ligne à déplier. Ne pas remettre de longues listes ouvertes. Dans `admin.html`, les deux cartes « livres » restent en premier.
    **Lots d'envoi (31/12/2026)** : la case « لم يتسلّموا الكتاب » est divisée en « الدفعة الأولى », « الثانية »… (colonne `lot`, section 26 de `supabase/schema.sql`), la plus ancienne d'abord, et par date de commande dans chaque lot. Le filtre « 📦 أُرسلت » est divisé de la même façon (`parLots()`).
    La base numérote seule au passage en `envoyee` / `arrivee` (même jour = même lot) ; correction à la main dans « ✏️ Modifier ».
    **Livraison en voiture (31/12/2026)** : `livraison_perso` = true (section 25 de `supabase/schema.sql`) : la commande sort des filtres (confirmées…) et n'est plus que dans la case « 🚗 » (`afficherVoiture()`, qui propose les clients du Grand Tunis) ;
    « سلّمته الكتاب » la passe en `livree`, sans frais de poste dans l'argent. Le client voit toujours « confirmée » puis « livrée » dans son suivi.
    Chaque commande a un `code_suivi` (8 caractères hexadécimaux aléatoires) ; sous la promo, `#suivi` (`suivi.js`) : le client tape le code et voit l'étape
    (fonction publique `suivi_commande(code)`, qui ne renvoie que statut, date et quantités ; section 21 de `supabase/schema.sql`).
    **Code affiché après la commande (31/12/2026)** : le code est créé dans `commande.js` (`nouveauCode()`, même format), envoyé avec la commande
    et montré dans `#cmd-merci` avec « 📋 Copier » (un visiteur n'a pas le droit de relire sa commande dans la base).
  - **Livres des élèves en présentiel (23/12/2026)** : `livres-presentiel-admin.html` (carte dans `admin.html`), pour les livres remis en main propre
    (rien à voir avec `commandes_livres`). Liste des élèves `mode = 'presentiel'` actifs, par classe : « Livre pris » et « Payé », chacun avec sa date (modifiable).
    Table `livres_presentiel` (`eleve_id`, `edition`, `pris_le`, `paye_le` ; administrateur seulement ; section 20 de `supabase/schema.sql`).
    Pour le trimestre suivant : changer `EDITION` dans la page, les anciennes lignes restent.
  - **Ordre de l'accueil (17/12/2026, demande de Faycel)** : 1) bloc rouge « التسجيل » (nouveau) ou « فضائي » (déjà inscrit, `acces.js`),
    2) les nouveaux livres `#livres-t2`, 3) le reste. Carte « Espace élève » (`#hm-btn-espace-eleve`) : « Créer mon compte » pour un nouveau,
    « Mon espace » si connecté, « Se connecter » si déjà inscrit sur l'appareil (`acces.js`). Carte « Cours à distance » : prix « 60 DT par mois »
    en grand en haut (`.hm-space-prix`) et bouton « 📩 Demande d'inscription » → `inscription-enfant.html`.
    Section « Mes livres » (`#livres`, anciens livres) : grille de 3 couvertures sans bouton de commande (`.hm-books-archive`) ; seuls les livres
    du 2ème trimestre se commandent (lien vers `#livres-t2`).
- Élève : `eleve.html` (séances, documents par matière → trimestre, série + correction)
- Tableau d'honneur hebdomadaire (31/10/2026) : `honneur.js` + `honneur.css`, affiché dans la section `#honneur` de `index.html`
  (public, sans connexion) et en haut de `parcours/index.html` (« لوحة الشرف », onglet du niveau de l'élève). Il montre les 3 premiers
  de chaque niveau sur les 7 derniers jours : prénom + initiale du nom, leçons réussies, étoiles, pourcentage (tri dans cet ordre).
  Données : fonction Supabase `tableau_honneur()` (n'expose jamais email, téléphone ni nom complet) qui lit `progression_journal`
  (rempli automatiquement par le trigger `prive.noter_progres()` à chaque progrès ; aucun accès API direct). Si la fonction est
  absente, la section se cache toute seule. Le compte administrateur et les fiches « archive » sont exclus.
- « رسائلي » (31/10/2026) : `messages.js` (+ `honneur.css`), carte en haut de `eleve.html` (`#messages-zone`). Table `messages`
  (lecture seule pour l'élève ; écriture uniquement par fonctions) : message de félicitations hebdomadaire créé par
  `generer_mes_messages()` quand l'élève ouvre son espace et se trouve dans le top 3 (un par semaine ISO), message automatique à la
  délivrance d'un certificat (trigger `prive.message_certificat()`), message personnel du professeur via `envoyer_message(uuid, titre,
  texte)` (administrateur seulement, pas encore de bouton dans les pages d'administration). Les 30 derniers messages sont gardés.
- Parent : `parent.html` (code de l'enfant, présences, paiements)
- Administration (en français) : `admin.html`, `eleves.html` (fiche élève + paiements),
  `parents.html`, `classes.html`, `seances-admin.html`, `presence-admin.html`
  (appel par classe + registre), `documents-admin.html` (photos / PDF),
  `parcours-admin.html` (suivi des cours par niveaux : progression, questions ratées, certificats)
  `annonces-admin.html` (annonces affichées en haut de `eleve.html` / `parent.html`, par public et niveau)
- Cours par niveaux (élèves, en arabe) : dossier `parcours/`
  - `index.html` (« دروسي », leçons du niveau de l'élève), `lecon.html?l=<id>` (une leçon),
    `certificat.html?n=PF-AAAA-NNNN` (vérification publique d'un certificat, QR code).
  - `moteur.js` (moteur des leçons), `geo.js` (figures SVG), `certificat.js` (certificat),
    `catalogue.js` (liste des leçons), contenu de chaque leçon : stockage privé `lecons` (voir « Sécurité »).
  - Tables Supabase `progression` (une ligne par élève et par leçon), `parties` et `certificats`
    (UN certificat par partie : algèbre, géométrie ; numéro unique, nom pris dans la fiche élève) ;
    fonctions `delivrer_certificat_partie`,
    `verifier_certificat` (section 10 de `supabase/schema.sql`).
  - Le « mode professeur » (toutes les réponses) n'apparaît que pour l'administrateur.
  - 7 أساسي (trimestre 1) complet : 8 leçons d'algèbre `7-lecon1…8-*.js` et 4 de géométrie `7-geo1…4-*.js`
    (ids `7-geo-droites`, `7-geo-mediatrice`, `7-geo-cercle-droite`, `7-geo-angles`), parties `7-algebre-t1` / `7-geometrie-t1`.
  - Figures de géométrie : `geo.js` contient aussi `dessin({...})` (droites infinies, demi-droites, angle droit, codage
    des longueurs, arcs de compas, angles) et `pol(P, r, angle)`. Ne pas écrire de texte arabe dans les SVG (mettre les
    légendes en HTML sous la figure).
  - Réponses numériques : le moteur accepte une unité facultative à la fin (« 60° », « 3 cm »).
  - Niveaux en ligne (trimestre 1) : 8 أساسي (8 leçons) et 9 أساسي (9 leçons : 6 algèbre `9-lecon*.js`,
    3 géométrie `9-geo*.js`), avec les parties `8-algebre-t1`, `8-geometrie-t1`, `9-algebre-t1`, `9-geometrie-t1`.
  - 1 ثانوي (trimestre 1, **en français** car c'est la langue d'enseignement en Tunisie) : 8 leçons d'algèbre `1-lecon1…8-*.js` et 5 de géométrie `1-geo1…5-*.js`,
    parties `1-algebre-t1` / `1-geometrie-t1` (certificats en arabe). Une leçon française déclare `langue: "fr"` : le moteur affiche le contenu en LTR
    (fonctions `T()` / `B()`, classe `.fr` dans `moteur.css`), les boutons et messages restent en arabe. Titres du catalogue en français.
    Trimestres 2 et 3 de 1 ثانوي : pas encore faits.
  - Aperçu « comme un élève » (`apercu.js`, administrateur uniquement) : barre en haut de `admin.html`,
    `eleve.html`, `parcours/` et `parcours-admin.html` ; le niveau choisi (7, 8, 9 أساسي, 1 ثانوي) est gardé
    dans le navigateur (`localStorage` « pf_apercu ») et affiche un « تلميذ مستوى … (تجريبي) ».
  - Types `expr` / `facteur` : le moteur accepte `a`, `b` et aussi `x`, `y`, `x²` (ou `x^2`) ; une question peut
    préciser `aide` (texte sous la case) et `ph` (texte d'exemple dans la case).

## Règles de fonctionnement

- Niveaux : 7, 8, 9 أساسي et 1 ثانوي.
- Élèves en présentiel (classe + parent + code d'accès envoyé par WhatsApp) ou à distance
  (inscription libre, choix du niveau).
- Appel : tous présents par défaut, on touche les absents ; la séance est créée
  automatiquement. Un élève n'est compté qu'à partir de sa `date_debut`.
- Paiements : en **nombre de séances** (4, 8, 12…), **1 séance = 25 DT**, avec la date.
  Reste à payer = séances suivies (présent) − séances payées. Pas de notion de « mois ».

## Façon de travailler avec Faycel

- Expliquer en **dialecte tunisien**, **étape par étape**, une étape à la fois, **toujours avec
  les liens** à ouvrir.
- Textes du site côté élèves / parents en arabe **فصحى** (et français) ; pages
  d'administration en français.
- Proposer et se mettre d'accord avant une grosse refonte ; pour le reste, faire soi-même.
- Livres du 2ème trimestre : **30 DT le livre + 3 DT de livraison** (affiché dans `.hm-promo-prix` et le total de la fenêtre de commande, demande de Faycel le 25/12/2026) ; ne pas citer les collèges où il enseigne.

## Notes techniques

- Les fichiers HTML / CSS / `script.js` sont en fins de ligne CRLF : les conserver.
- Après une modification de CSS / JS, augmenter le numéro `?v=` dans les pages et
  `CACHE_NAME` dans `sw.js`.
- Le schéma de la base est tenu à jour dans `supabase/schema.sql`.
- Ne pas supprimer `googled179e0f4796b59bb.html` ni `google25415fdafefb95f9.html`
  (validation Google Search Console).

## Sécurité (28/10/2026)

- **Chaque élève ne voit que son niveau** (et un parent, celui de ses enfants) : fonction `prive.niveaux_autorises()` et
  policies `*_lecture` (documents, séances, annonces, cours, devoirs, parties). Un nouveau tableau qui contient un
  niveau doit suivre le même modèle. Une fiche élève « archive » ne donne plus accès au contenu.
- **Texte venant d'un visiteur** (noms, email, téléphone, message…) : toujours afficher avec `echapperHtml()` dans
  `script.js`. En plus, la base retire `< > " \`` à l'écriture (triggers `prive.nettoyer_*`, `prive.controler_demande`).
- `demandes_inscription` : 3 demandes max par numéro WhatsApp et par jour, 40 par heure (anti-spam).
- Certificats : numéro `PF-AAAA-NNNN-XXXXXX` (suffixe aléatoire, non devinable) ; un élève ne reçoit que les
  certificats de son niveau.
- `supabase-js` est épinglé (version 2.118.0) avec une empreinte SRI dans `script.js` et les pages `parcours/`.
  Pour changer de version, recalculer l'empreinte (sha384) du fichier `dist/umd/supabase.js` correspondant.
- **PDF des séries privés (02/11/2026)** : les PDF sont dans le stockage Supabase **privé** `documents` (chemin `series/<nom>.pdf`
  = colonne `documents.lien`), jamais dans le dépôt GitHub. Le site crée un lien temporaire de 10 minutes au clic
  (`urlSignee()` dans `script.js`, boutons `.doc-pdf`) ; sans compte connecté, ou hors du niveau de l'élève, le lien est refusé
  (policy `documents_lecture_fichiers`, section 13 de `supabase/schema.sql`). Pour ajouter un PDF : l'envoyer par
  « documents-admin.html » (jamais dans le dossier `series/` du dépôt, supprimé).
- **Leçons interactives privées (02/11/2026)** : le contenu des leçons (réponses comprises) n'est plus dans le dépôt : il est dans le
  stockage Supabase privé `lecons` (objets `lecons/<f>.js`). `parcours/lecon.html` et `parcours-admin.html` le lisent avec
  `storage.download()` puis l'exécutent ; refusé sans compte connecté ou hors du niveau de l'élève (section 14 de `supabase/schema.sql`,
  niveau déduit du préfixe du fichier). Pour ajouter une leçon : envoyer `lecons/<f>.js` dans le bucket `lecons` (tableau de bord
  Supabase → Storage) puis l'ajouter dans `catalogue.js` (titre et sous-titre restent publics) ; ne plus créer de `parcours/lecons/`.
- **QCM par niveau (02/11/2026)** : `parcours/qcm.html` (élève) + `qcm-admin.html` (administrateur : import du fichier `qcm-tout.json` et suivi).
  400 questions : 100 par niveau (7, 8, 9 أساسي ; 1 ثانوي en français) = série « قبل فرض المراقبة عدد 2 » (`dc2`, 50) puis « قبل الفرض
  التأليفي عدد 1 » (`ds1`, 50), numérotées `ordre` 1..100. Tables `qcm_questions` (lisible par l'administrateur seulement : la bonne réponse
  et l'explication ne sortent que par les fonctions) et `qcm_reponses` ; fonctions `qcm_charger` (liste sans bonne réponse), `qcm_repondre`
  (une seule réponse par question, il faut avoir répondu à la précédente), `qcm_certificat` (après les 100 questions ; certificat `lecon = 'qcm-<niveau>'`,
  titre « تدريبات QCM », note = nombre de bonnes réponses), `qcm_importer`, `qcm_suivi` (section 15 de `supabase/schema.sql`). Le niveau vient de la fiche
  élève ; l'administrateur teste avec l'aperçu (`apercu.js`) ou `?niv=`. Cartes d'accès dans `parcours/index.html` et `eleve.html`.
  Pour ajouter ou corriger des questions : modifier le JSON et le réimporter (mêmes `id` = mise à jour).
- **Avis des élèves sur le site (13/11/2026)** : carte « ما رأيك في الموقع؟ / Que penses-tu du site ? » dans `eleve.html` (`#avis-zone`, `avis.js` + `avis.css`).
  L'élève donne de 1 à 5 étoiles (modifiable) ; juste après, il voit le pourcentage d'élèves satisfaits (notes 4 et 5), la moyenne et le nombre d'avis.
  Les chiffres ne sont visibles qu'après avoir noté. Table `avis_site` (aucun accès direct) + fonctions `donner_avis_site(int)` et `mon_avis_site()`
  (section 16 de `supabase/schema.sql`, déjà appliquée). Réservé aux élèves (fiche non archivée) ; la note du compte administrateur n'est jamais enregistrée ni comptée
  (il voit les chiffres en aperçu). Ne PAS publier ces notes comme « AggregateRating » dans le balisage Google : un site qui s'évalue lui-même n'est pas éligible aux étoiles.
- **Pages publiques pour Google (13/11/2026)** : dossier `exercices/` (`exercices.css`) : une page d'accueil `exercices/index.html` (choix du niveau) et une page par niveau et par partie
  (`7-algebre`, `7-geometrie`, `8-…`, `9-…`, `1-…` ; les pages de 1 ثانوي sont en français, `dir="ltr"`). Contenu ouvert à tous : titre, présentation des leçons (titres du catalogue),
  2 exercices d'échantillon sans réponse, bouton d'inscription, liens vers les pages voisines. JAMAIS de correction, de réponse ni de PDF ici (le contenu complet reste privé).
  Les pages sont générées avec un petit script (non gardé dans le dépôt) ; pour une nouvelle page (ex. trimestre 2), copier une page existante, changer titre / leçons / exercices,
  l'ajouter à `sitemap.xml` et à `exercices/index.html`. Texte arabe (فصحى), lettres et symboles mathématiques dans `<span class="ltr">`, aucun balisage d'avis/étoiles.
  L'accueil (`index.html`) renvoie vers `exercices/index.html` depuis son pied de page.
- **Séries « ما قبل الفرض التأليفي عدد 1 » (23/11/2026)** : dans la table `documents`, `numero` de 1 à 5 = avant le DC n°1, 6 à 10 = avant le DC n°2, et **`numero` 101 à 110 = séries avant le devoir de synthèse n°1** (101 = série 1…), regroupées sous le bouton « ما قبل الفرض التأليفي عدد 1 » (clé de groupe 100 dans `htmlListeTrimestre()` de `script.js`) ; la série (type « Série d'exercices ») et sa correction (type « Correction ») ont le même `numero`. Le bouton « Bientôt » disparaît dès qu'il existe une série `numero` > 100 en trimestre 1. Les PDF vont dans le stockage privé `documents` (`series/7e-fdt1-serie<n>-enonce.pdf` / `-correction.pdf`).
- **Carte « Résumés » (24/11/2026)** : 4e carte de l'espace élève (`#tuile-resumes` dans `eleve.html`, gestionnaire dans `script.js`). Une ligne par niveau dans `documents`
  avec `type_fichier = 'Résumé'` et les 3 images dans `fichiers` (`[{chemin, type: "image/png"}]`, objets du stockage privé `documents`, noms latins `7e-fdt1-resume1-….png`) ;
  la carte ouvre la visionneuse (`.doc-voir`) avec les images du niveau (la policy `documents_lecture` limite déjà au niveau de l'élève). Les « Résumé » sont exclus de la liste « Devoirs » (`htmlDocuments`).
- Limite connue : un élève connecté peut toujours enregistrer ou partager ce qu'il a le droit de voir (PDF, leçon).
- À activer dans Supabase (Authentication → Policies/Passwords) : « Leaked password protection ».
- **Cours de français, 7 أساسي, trimestre 1 (13/11/2026)** : 15 leçons interactives en français (`matiere: "francais"` dans `parcours/catalogue.js`, ids `7-fr-<module>-<sujet>`,
  `module` 0 = rappels, 1 = « En famille », 2 = « Vivre en ville, vivre à la campagne »), chacune de 4 niveaux + un examen. Affichées par `parcours/index.html?m=francais`
  (tuile « Cours de français » dans `eleve.html`, onglet Français) ; les mathématiques restent la vue par défaut. **Un seul certificat** (partie `7-francais-t1`, titre « اللغة الفرنسية »,
  table `public.parties`, section 10 bis de `supabase/schema.sql`) après réussite des 15 examens. Les fichiers de leçon sont dans le stockage privé `lecons` comme les autres (`lecons/7-fr-….js`).
  Le moteur (`moteur.js`) a un nouveau type de question `ordre` (remettre des mots dans l'ordre, `rep` = mots dans l'ordre, `alt` = autres ordres acceptés), l'option `texte` (texte de lecture
  affiché au-dessus de la question), `numDepart` (numérotation des niveaux) et accepte l'apostrophe typographique. Pour ajouter une leçon de français : même procédé que pour les maths.
- **QCM de français, 7 أساسي (13/11/2026)** : 100 questions (`id` `fr7dc1-01…`, `fr7ds1-01…`, colonne `matiere = 'francais'` de `qcm_questions`) : 50 « قبل فرض المراقبة عدد 1 » (`dc1`) puis 50 « قبل الفرض التأليفي عدد 1 » (`ds1`), `ordre` 1..100. Même système que les maths (fonctions `qcm_charger(p_niveau, p_matiere)`, `qcm_certificat(p_niveau, p_matiere)`, section 17 de `supabase/schema.sql`), ouvert par `parcours/qcm.html?m=francais` ; certificat `lecon = 'qcm-fr-7'` (titre « تدريبات QCM الفرنسية »). Les ids des maths commencent par `q`, ceux du français par `fr` (utilisé par `parcours/index.html` pour compter les réponses). Un texte de lecture se met dans l'énoncé (retours à la ligne gardés).
- **Comptes « famille » à plusieurs niveaux (24/11/2026)** : certains parents ont deux enfants (ex. 7 et 8 أساسي) sur le même e-mail Google. La table privée `prive.niveaux_multiples`
  (liste blanche : `user_id` + `niveaux`) donne à ces seuls comptes le droit de basculer de niveau ; `niveaux.js` (inclus dans `eleve.html`, `parcours/index.html`, `parcours/qcm.html`)
  affiche en haut une barre « اختر المستوى » avec un bouton par niveau, qui appelle `changer_niveau(niveau)` (change `eleves.classe`, refuse tout niveau hors liste) ; `mes_niveaux()` renvoie
  `{niveaux, actuel}` (objet vide pour tous les autres comptes : aucune barre). Tout le reste du site lit toujours `eleves.classe`, donc leçons, QCM, séries et certificats suivent le niveau choisi ;
  la progression est séparée par niveau car les identifiants de leçons / questions portent le niveau. Deux comptes inscrits pour l'instant (Dhekra Hlaiem et Kaoula Younes, 7 + 8 أساسي) ;
  pour en ajouter un : `insert into prive.niveaux_multiples` (voir section 18 de `supabase/schema.sql`).
