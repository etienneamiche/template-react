# Architecture — template-react

## Vue d'ensemble

Un template Copier : `copier copy` écrit dans le `frontend/` d'un projet harnessé un front React, seul ou relié au back de template-dotnet par sa spécification OpenAPI (`api: openapi`), avec ou sans utilisateur connecté (`auth`), qui passe aussitôt ses contrôles. `copier update` y reporte ensuite les évolutions du template, sans toucher aux fichiers propres à l'app.

| Élément | Rôle |
|---|---|
| `copier.yml` | Questions (`project_name`, `theme`, `port`), questions de liaison, enregistrées (`has_backend`, `api`, `back_port`, `auth`, `google`), et leurs refus, fichiers jamais écrasés (`_skip_if_exists`) |
| `template/` | Le contenu copié ; un fichier en `.jinja` reçoit les réponses, les autres sont copiés tels quels |
| `scripts/test.ps1` | Génère un projet par thème dans un dossier temporaire et y lance tous les contrôles ; puis un projet `api: openapi` à côté du back de template-dotnet, dont le client régénéré doit égaler le client livré, pour chaque valeur d'`auth`, avec et sans `google` ; puis le scénario `update`, où un changement de la variante `api: openapi` doit arriver par `copier update` sans `--data`. Construit et lance l'image, avec et sans `api: openapi` |

## Composants

Le front généré suit le module `react` du harness :

- **`src/main.tsx`** : lit `/config.js`, puis rend l'app ou la page d'erreur de configuration. Au-dessus des deux, `useAppearance` de `@marblestudio/ui` applique le mode clair, sombre ou système choisi dans l'en-tête et retenu dans le navigateur.
- **`src/app/`** : `App` (fournisseurs de config, du cache TanStack Query avec `api: openapi`, et d'infobulles, puis le routeur), `router.ts` (page d'erreur par défaut de chaque route, page « introuvable »), le contexte de config (`ConfigProvider`, `useConfig`), `theme.ts`, le thème de l'app, et `AppearanceChoice`, le choix du mode placé dans l'en-tête.
- **`src/app/auth/`** (`auth`) : `AuthProvider` lit l'utilisateur courant avant d'afficher l'app et le donne par contexte (`useCurrentUser`, `useCan`, `RequirePermission`) ; `apiFetch`, par où passe chaque appel du client généré, ajoute l'utilisateur impersonné et repère la session expirée ; le menu de l'utilisateur, le choix et le bandeau d'impersonation. Avec `auth: oidc`, `OidcProvider` l'enveloppe : il affiche `SignInPage` tant que personne n'est connecté, traite le retour d'Authelia et donne la connexion et la déconnexion par contexte ; `oidc.ts` tient le jeton, qu'`apiFetch` lit hors de React. Les permissions propres à l'app sont dans `src/permissions.ts`.
- **`src/routes/`** : la racine (en-tête, avec le logo `public/favicon.svg` et le choix du mode, pied de page, notifications), l'accueil et le contact. `src/routeTree.gen.ts` en est déduit par le routeur.
- **`src/features/contact/`** : un formulaire react-hook-form et zod, avec son schéma et ses tests, comme modèle de feature. Avec `api: openapi`, `contact.queries.ts` l'envoie à l'API et traduit sa réponse : envoyé, erreurs par champ, refus par une règle de l'API (422), ou échec.
- **`src/api/generated/`** (`api: openapi`) : le client généré par Orval depuis `../backend/openapi.json` (`orval.config.ts`), jamais modifié à la main.
- **`src/i18n/`** : react-i18next, clés typées ; un espace de noms par feature, plus `common` pour l'enveloppe et les pages de `src/routes/` (propre à l'app) et `app` pour les pages de `src/app/` (suit le template). Les messages de zod en français.
- **`Dockerfile`, `nginx.conf`** : l'image du front, les fichiers statiques du build servis par nginx sans droits root. Elle se construit depuis `frontend/` seul et n'embarque pas `/config.js`, que chaque environnement fournit.
- **`@marblestudio/ui`** : composants et thème, installés depuis npm.

## Données

- **`api: none`** : pas de backend ni d'API.
- **`api: openapi`** : le front appelle `/api` sur sa propre origine ; en local, Vite relaie vers le back (`back_port`). Les réponses sont typées par le client généré ; les erreurs de validation (Problem Details, `errors` par propriété) reviennent sur les champs du formulaire.
- **`auth`** : l'utilisateur et ses permissions viennent de `/api/me`. L'identifiant de l'utilisateur impersonné vit dans la `sessionStorage` de l'onglet ; l'API vérifie à chaque appel le droit de l'utiliser.
- **`auth: oidc`** : les jetons viennent d'Authelia et vivent aussi dans la `sessionStorage` de l'onglet. Le front ne décide rien d'après leur contenu : l'API les vérifie et dit qui est l'utilisateur.

Hors de l'API, la seule entrée externe est `/config.js`, validée par zod au démarrage ; l'état de navigation vit dans l'URL, validé par `validateSearch`.

## Décisions

Les décisions importantes sont consignées dans `docs/adr/`, une par fichier. Les choix techniques du front généré sont expliqués dans le README.
