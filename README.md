# template-react

Template [Copier](https://copier.readthedocs.io/) du front React de l'écosystème `services`. Il génère dans `frontend/` un front qui démarre, passe ses contrôles et suit les conventions du module `react` du harness.

## Générer un front

Depuis la racine d'un projet qui a reçu le harness avec le module `react` :

```powershell
copier copy <chemin-ou-url-de-template-react> frontend
cd frontend
pnpm install
pnpm dev
```

En interactif, garder les valeurs par défaut des questions de liaison (`has_backend`, `api`, `back_port`, `auth`, `google`) : un front relié à un back se crée par `services`, qui les passe ensemble par `--data`. `has_backend` est posée avant `api`, et son validateur refuse « oui » tant qu'`api` ne vaut pas `openapi`.

Le front lit sa config Biome dans `../.harness/modules/react/biome.json` : il vit dans le `frontend/` d'un projet harnessé, pas seul.

Plus tard, `copier update` dans `frontend/` reporte les évolutions du template. Les fichiers propres à l'app ne sont jamais écrasés : `src/features/`, `src/routes/`, `src/routeTree.gen.ts`, le client `src/api/` (`api: openapi`), les permissions `src/permissions.ts` (`auth`), les traductions `common.json` et `contact.json`, le logo `public/favicon.svg` et `public/config.js`. Les textes des pages de `src/app/` sont dans `app.json`, qui suit le template.

**Une app créée avant le choix clair, sombre ou système** (v0.8.0 ou moins) reçoit tout sauf le menu : son en-tête est dans `src/routes/__root.tsx`, jamais écrasé. Après la mise à jour :

1. `pnpm install`, pour `@marblestudio/ui` 0.2.0 : sans lui, `typecheck` échoue.
2. Placer `<AppearanceChoice />` (de `@/app/AppearanceChoice`) dans l'en-tête, avant `<UserMenu />` s'il existe. Sans lui, le mode suit toujours le système, mais les tests livrés qui ouvrent le menu échouent. Si `App.test.tsx` ou `e2e/home.spec.ts` est en conflit, y garder les contrôles du menu : reprendre en bloc la version de l'app les perdrait sans signal.

**Une app créée avant le logo commun** (v0.9.0 ou moins) reçoit `public/favicon.svg`, sauf si elle a déjà le sien, et l'icône d'onglet dans `index.html`. Le logo de l'en-tête reste à ajouter dans `src/routes/__root.tsx`, avant le nom de l'app : `<img src="/favicon.svg" alt="" className="size-6" />`.

## Options

| Question | Valeurs | Effet |
|---|---|---|
| `project_name` | minuscules, chiffres, tirets | Nom du paquet (`<nom>-frontend`) et de l'app à l'écran. Par défaut, le dossier parent |
| `theme` | `tech` · `app` · `spare` | Le seul thème de `@marblestudio/ui` importé, `data-theme` dans `index.html` et la constante de `src/app/theme.ts`. Fixé à la création |
| `port` | entier | Port de `pnpm dev` et `pnpm preview` (5173 par défaut) |

Les questions de liaison relient les briques entre elles ; `services` les passe par `--data` :

| Question de liaison | Valeurs | Effet |
|---|---|---|
| `has_backend` | `false` (défaut) · `true` | Le projet a un back dans `backend/` (template-dotnet) ; va avec `api: openapi` |
| `api` | `none` (défaut) · `openapi` | `openapi` : client de l'API généré par Orval, TanStack Query, proxy `/api` vers le back (voir « Avec `api: openapi` ») |
| `back_port` | entier de 1024 à 65535 | Port de l'API en local, vers lequel `pnpm dev` et `pnpm preview` relaient `/api` (5080 par défaut). Posée seulement avec `has_backend: true` |
| `auth` | `none` (défaut) · `forward-auth` · `oidc` | Utilisateur courant, permissions et impersonation ; avec `oidc`, connexion et déconnexion (voir « Avec `auth` »). La même valeur que le back ; va avec `api: openapi`. Se choisit à la création |
| `google` | `false` (défaut) · `true` | Bouton « Se connecter avec Google » sur la page de connexion, sans effet avec Authelia. Posée seulement avec `auth: oidc` |

`has_backend: true` et `api: openapi` vont ensemble : l'un sans l'autre est refusé. Ces réponses sont enregistrées dans `.copier-answers.react.yml` : `copier update` les reprend sans `--data`, et rend avec elles l'ancienne et la nouvelle version de sa fusion. Un projet créé avant v0.4.0 ne les a pas. L'ancien rendu de la fusion ne lit que le fichier de réponses : sans elles, il part de leurs valeurs par défaut. Une mise à jour sans elles enregistrerait `has_backend: false` et `api: none` sans rien signaler, et les mises à jour suivantes ne feraient plus évoluer la partie reliée au back. Les repasser par `--data` seulement ne suffit pas non plus : l'ancien rendu reste sans back, et les fichiers reliés au back peuvent tous être en conflit. Un front seul n'a rien à faire : ses réponses valent leur défaut. Pour un front relié à un back, avant la première mise à jour, les insérer donc à la main dans le fichier de réponses (malgré son en-tête, c'est le seul cas où le modifier), à la place où Copier les écrit : les clés en `_` restent en tête, puis `api: openapi`, `auth: none`, `back_port: <port de l'API passé à la création, 5080 par défaut>` et `has_backend: true`, avant `port`. Puis committer : la fusion est alors juste. Si un conflit apparaît sur le fichier de réponses, garder le côté « after updating ».

## Ce qui est généré

```
frontend/
├── e2e/                   parcours Playwright, contrôlés par axe
├── public/config.js       la config de l'environnement, lue avant l'app
├── Dockerfile · nginx.conf · .dockerignore   l'image du front (voir « L'image »)
└── src/
    ├── app/               fournisseurs, routeur, pages d'erreur, thème et choix du mode
    ├── routes/            une route par fichier (accueil, contact)
    ├── features/contact/  un formulaire d'exemple, son schéma et ses tests
    ├── shared/            ui/, lib/, hooks/ : ce que les features partagent
    ├── i18n/fr/           un fichier de traduction par feature
    └── config.ts          lecture et validation de /config.js
```

### Avec `api: openapi`

```
frontend/
├── orval.config.ts                  le client, généré depuis ../backend/openapi.json
└── src/
    ├── api/generated/               le client Orval (fetch, hooks TanStack Query), jamais modifié à la main
    ├── test/server.ts               l'API simulée par MSW dans les tests
    └── features/contact/
        └── contact.queries.ts       l'envoi du message, par le client généré
```

`openapi.json` est écrit par le build du back (template-dotnet v0.3.0 ou plus). Après un changement de l'API : `pnpm api:generate`, puis le compilateur signale ce qui casse. Le formulaire de contact envoie alors son message à `POST /api/contact/messages` : les erreurs de validation de l'API (Problem Details) s'affichent sur leurs champs, un refus par une règle (422) en notification avec son motif, une panne en notification qui invite à réessayer. Dans les tests, l'API est simulée par MSW : chaque test donne ses réponses, une requête sans réponse prévue fait échouer le test. En local, `pnpm dev` relaie `/api` vers `http://localhost:<back_port>` : le front appelle sa propre origine, sans CORS ni adresse du back dans le code.

### Avec `auth`

```
frontend/src/
├── permissions.ts             les permissions de l'app, les mêmes que Shared/Permissions.cs du back
└── app/auth/
    ├── AuthProvider.tsx       lit /api/me avant d'afficher l'app
    ├── useCan.ts              useCan(permissions.contact.send) : masquer ce qui n'est pas permis
    ├── RequirePermission.tsx  une page réservée à une permission
    ├── UserMenu.tsx           le nom de l'utilisateur, et « Naviguer en tant que… »
    ├── ImpersonationBanner.tsx
    ├── apiFetch.ts            le point de passage de chaque appel du client généré
    ├── OidcProvider.tsx       (oidc) la connexion par Authelia, avant AuthProvider
    ├── SignInPage.tsx         (oidc) la page de connexion, avec le bouton Google (google)
    └── oidc.ts                (oidc) le jeton envoyé à l'API, et son renouvellement
```

- **L'utilisateur et ses permissions viennent de `GET /api/me`** (template-dotnet v0.5.0 ou plus), jamais d'un en-tête ni d'un jeton lu par le front. L'app ne s'affiche qu'une fois l'utilisateur connu. Sans la permission `Contact.Send`, l'exemple masque les liens vers le formulaire et affiche « Accès refusé » à qui suit un lien. Masquer sert à l'utilisateur : c'est l'API qui refuse.
- **`forward-auth`** : Traefik exige la session Authelia avant de servir l'app, le front ne contient donc ni page de connexion ni jeton. Quand la session expire, l'appel d'API reçoit un 401, ou une redirection vers Authelia qu'`apiFetch` ne suit pas et traite de même. Un bandeau propose alors de se reconnecter, en rechargeant la page, sans effacer ce que l'utilisateur écrivait. Il n'y a pas de lien de déconnexion : elle se fait sur la page d'Authelia.
- **`oidc`** : l'app connecte elle-même l'utilisateur (`oidc-client-ts` et `react-oidc-context`, code d'autorisation avec PKCE, sans secret).
  - **Configuration** : `/config.js` donne l'émetteur et le client, les mêmes que `MarbleStudio__Auth__Authority` et `MarbleStudio__Auth__Audience` du back : `oidc: { authority: 'https://<authelia>', clientId: '<client>' }`. Ils sont exigés hors de l'environnement `local`. En local, sans eux, il n'y a ni page de connexion ni déconnexion : l'API connecte son utilisateur fictif.
  - **Côté Authelia**, sous `identity_providers.oidc`. Aucun de ces réglages n'est la valeur par défaut : sans eux, le navigateur n'a pas le droit de demander le jeton, ou l'API le refuse, ou l'utilisateur n'a aucun rôle.

    ```yaml
    cors:
      endpoints: [token]                                # l'app demande le jeton depuis le navigateur
      allowed_origins_from_client_redirect_uris: true
    claims_policies:
      app:
        access_token: [name, preferred_username, email, groups]   # l'API lit l'utilisateur dans ce jeton
    clients:
      - client_id: <client>
        public: true
        require_pkce: true
        pkce_challenge_method: S256
        token_endpoint_auth_method: none
        authorization_policy: two_factor
        redirect_uris: ['https://<app>/']
        scopes: [openid, profile, email, groups, offline_access]
        response_types: [code]
        grant_types: [authorization_code, refresh_token]
        access_token_signed_response_alg: RS256         # un jeton lisible par l'API, et non opaque
        audience: [<client>]                            # le back le vérifie
        requested_audience_mode: implicit
        claims_policy: app
    ```

    Authelia demande à l'utilisateur son accord à chaque connexion, même en `consent_mode: implicit` : c'est l'effet de la portée `offline_access`.
  - **Le jeton** vit dans la `sessionStorage` de l'onglet : fermer l'onglet l'oublie, et un nouvel onglet passe par la page de connexion, où Authelia reconnaît la session ouverte. `apiFetch` le joint à chaque appel et le renouvelle quand il reste moins d'une minute, une seule fois pour les appels simultanés. Si Authelia refuse de le renouveler, l'API répond 401 et le bandeau propose de se reconnecter ; s'il est seulement injoignable, l'appel échoue comme une panne du réseau.
  - **Les jetons ci-dessus ont été vérifiés avec Authelia 4.39 ; l'app entière, pas encore.** À vérifier alors : fermer la session Authelia ailleurs doit aussi arrêter les renouvellements. `offline_access` permet à un jeton de renouvellement de survivre à la session : cela dépend de sa configuration.
  - **La déconnexion**, dans le menu de l'utilisateur, oublie les jetons et l'utilisateur impersonné, puis demande au serveur de fermer sa session. Authelia ne le permet pas encore (*RP-Initiated Logout*) : la session y reste ouverte, et un message le dit à l'utilisateur, à chaque déconnexion. Se reconnecter l'oublie aussi : un autre utilisateur a pu prendre la place.
- **`google`** : le bouton suit le même chemin que l'autre, avec le paramètre `source=google` dans la demande d'autorisation. Aucune clé Google dans l'app. **Il ne sert à rien avec Authelia**, qui ne propose pas la connexion par Google : l'utilisateur arrive sur sa page ordinaire. Pour une app publique, la connexion Google est prévue dans le back ; le template ne la fait pas encore.
- **« Naviguer en tant que… »** apparaît avec la permission `Users.Impersonate` et cherche dans `GET /api/users`. Le choix est gardé dans l'onglet (`sessionStorage`), `apiFetch` l'envoie à chaque appel (`X-Impersonate-User`), et la page se recharge : rien de l'utilisateur précédent ne reste à l'écran ni en cache. Un bandeau permanent donne les deux noms et le retour à soi.
- **Dans les tests**, l'app tourne comme en local ; `e2e/signIn.spec.ts` (`oidc`) joue la connexion avec un Authelia simulé. `src/test/server.ts` connecte `testUser`, avec toutes les permissions de `src/permissions.ts` et `Users.Impersonate` ; un test qui en veut un autre répond lui-même à `/api/me`.
- **`auth` se choisit à la création** : les routes et le client généré ne sont jamais réécrits par une mise à jour. Changer la réponse d'un front existant ne suffit pas : `typecheck` échoue, car `src/app/auth/` arrive sans le client dont il a besoin. Pour terminer : passer d'abord le back à la même valeur (README de template-dotnet) et le compiler, lancer `pnpm api:generate`, puis reprendre d'un front neuf ce que la mise à jour ne touche pas : `UserMenu` dans `src/routes/__root.tsx`, `useCan` et `RequirePermission` dans les routes, et les réponses 401 et 403 dans les `*.queries.ts`. Vers `oidc`, donner aussi `oidc` dans le `/config.js` de chaque environnement déployé : sans lui, l'app affiche « Configuration invalide ». Entre `forward-auth` et `oidc`, les routes et le client sont les mêmes : après la mise à jour, il ne reste que `pnpm install`, le back et `/config.js`.

L'accueil mène au formulaire de contact : c'est un exemple vivant des conventions (route, paramètre d'URL typé, formulaire, traductions, tests), à remplacer par la première vraie feature.

| Commande | Rôle |
|---|---|
| `pnpm dev` | Serveur de développement |
| `pnpm lint` · `pnpm lint:fix` | Biome, avertissements compris |
| `pnpm typecheck` | TypeScript, après avoir réécrit l'arbre des routes |
| `pnpm routes` | Réécrit `src/routeTree.gen.ts` depuis `src/routes/` |
| `pnpm api:generate` | Réécrit `src/api/generated/` depuis `../backend/openapi.json` (`api: openapi`) |
| `pnpm test` · `pnpm coverage` | Vitest et Testing Library ; la couverture, affichée sans seuil, dans `coverage/` |
| `pnpm build` · `pnpm preview` | Build de production, puis servi en local |
| `pnpm test:e2e` | Playwright sur le build, en clair et en sombre, port libre requis (une fois : `pnpm exec playwright install chromium`) |

## L'image

Elle se construit depuis `frontend/` seul, sans le reste du dépôt, et exige `pnpm-lock.yaml` :

```powershell
docker build --tag <app>-front frontend
```

- **Fichiers statiques seulement**, servis par `nginx-unprivileged` sur le port 8080, sans droits root. Elle peut démarrer avec un système de fichiers en lecture seule, si `/tmp` reste inscriptible (le test le vérifie) : c'est au déploiement de l'activer.
- **`/config.js` n'est pas dans l'image** : chaque environnement monte le sien sur `/usr/share/nginx/html/config.js`. S'il manque, l'app affiche « Configuration invalide », au lieu de se croire en `local`.
- **Une adresse inconnue rend l'app**, qui affiche sa page « introuvable » ; un fichier absent de `/assets/` est un vrai 404.
- **Les source maps sont dans l'image, jamais servies** : elles contiennent le code source de l'app. Aucun fichier livré n'y renvoie, et une demande de `.map` reçoit un 404. Pour lire une erreur de production, les extraire de l'image de la même version, sans la démarrer : `docker create --name extract <image>`, `docker cp extract:/usr/share/nginx/html/assets ./maps`, puis `docker rm extract`.
- **Avec `api: openapi`, `/api` ne passe pas par nginx** : l'ingress l'envoie au back. Un appel qui arrive ici est une erreur de routage, et reçoit un 404.
- **Caches** : un an pour `/assets/`, dont les noms changent avec le contenu ; le reste est revalidé à chaque visite, donc un déploiement se voit au rechargement.
- **`/healthz`** répond aux sondes. Les logs sont en JSON, sans les paramètres d'URL : le retour de connexion y porte son code.

## Choix techniques

- **Vite et React 19 avec le React Compiler** : démarrage instantané, et pas de `useMemo` ni `useCallback` écrits à la main, le compilateur s'en charge.
- **TypeScript strict avec `noUncheckedIndexedAccess`** : un accès à un tableau ou un dictionnaire peut être `undefined`, le compilateur oblige à le traiter.
- **TanStack Router**, routes en fichiers : les liens et les paramètres sont typés, une route qui n'existe pas ne compile pas. `src/routeTree.gen.ts` est réécrit depuis `src/routes/` par `typecheck` et `build` (le CLI du routeur, avant `tsc`) et par le plugin de Vite pendant `dev` : une route ajoutée compile sans lancer le serveur. Il est versionné, donc présent dès le clone.
- **État de l'URL par `validateSearch` et zod**, sans bibliothèque de plus : le routeur valide déjà ses paramètres, une valeur inconnue est ignorée au lieu de casser la page (`/contact?subject=…`).
- **react-hook-form et zod via le `Form` de `@marblestudio/ui`** : un schéma par formulaire, dans `<feature>.schema.ts`, des messages traduits, et des champs reliés à leur libellé, leur aide et leur erreur pour les lecteurs d'écran.
- **react-i18next, un espace de noms par feature, clés typées** : une clé absente ne compile pas. Le français seul pour commencer ; une langue de plus ne demande que des fichiers.
- **Config dans `/config.js`, validée par zod au démarrage** : la même image sert tous les environnements, seul ce fichier change. Une config invalide affiche une page d'erreur claire, qui nomme le champ en cause avec le message de zod en français.
- **Mode clair, sombre ou système, au choix dans l'en-tête** : `AppearanceChoice` donne à `AppearanceMenu` de `@marblestudio/ui` le thème et les textes de l'app. Le choix est retenu dans le navigateur ; sans choix, le mode suit le système. `useAppearance`, appelé à la racine dans `main.tsx`, l'applique aussi aux pages sans en-tête : connexion, erreur de configuration.
- **Erreurs** : une page d'erreur par défaut pour chaque route et une page « introuvable », sans trace technique à l'écran.
- **`@marblestudio/ui` installé depuis npm** : une dépendance ordinaire, dont React, React DOM, react-hook-form et Tailwind sont des dépendances pairs : ils viennent de l'app, en un seul exemplaire. Le lockfile ne dépend d'aucun autre dépôt : une CI ou une image de l'app s'installe sans `libs`. Un correctif de `ui` dans la plage déclarée (`^0.2.0` : `0.2.x`) arrive sans toucher au `package.json` : dans un nouveau projet à l'installation, dans une app existante par `pnpm update @marblestudio/ui`. Une version hors de la plage (`0.3.0`) demande de monter la plage, dans le template comme dans l'app.
- **Orval et TanStack Query** (`api: openapi`) : le client vient de la spécification que le back écrit à son build, avec ses types, ses codes de réponse et ses hooks. Il est versionné, sans en-tête daté, donc identique à chaque génération. Le client `fetch` renvoie toute réponse, erreurs comprises, avec son statut : `contact.queries.ts` décide de ce qui est une erreur de champ, et les composants n'importent pas `api/generated/`.
- **`oidc-client-ts` et `react-oidc-context`** (`auth: oidc`) : le protocole (PKCE, état, retour) vient d'une bibliothèque, l'app ne garde que ses choix. Jetons en `sessionStorage`, pour qu'un rechargement garde la session et que la fermeture de l'onglet l'oublie. Renouvellement à la demande dans `apiFetch` plutôt que par minuterie : un seul endroit utilise le jeton de renouvellement. Pas de redirection automatique vers Authelia : après une déconnexion, elle reconnecterait l'utilisateur aussitôt.
- **Vitest, Testing Library et Playwright avec axe** : Vitest reprend la config de Vite, React Compiler compris, pour tester le code tel qu'il sera livré. Les composants sont testés comme un utilisateur les voit (rôles, textes), et le parcours critique est contrôlé par axe dans les deux modes.

Le build tient en un paquet d'environ 170 ko compressés, surtout React DOM et zod, que la config charge au démarrage ; Vite le signale au-delà de 500 ko non compressés.

## Faire évoluer le template

```powershell
pwsh -NoProfile -File scripts/test.ps1 -E2E
```

`scripts/test.ps1` génère un projet par thème dans un dossier temporaire, avec les changements non commités, puis lance lint, types, tests, build et, avec `-E2E`, Playwright. Il vérifie aussi qu'une route ajoutée passe `typecheck` sans serveur de dev. Il construit aussi l'image (Docker requis), avec et sans `api: openapi`, et la lance en lecture seule : routes, fichiers absents, source maps, caches, `/config.js` absent puis monté, logs. Le scénario `openapi` génère à côté le back de template-dotnet (son dernier tag, dépôt voisin `../template-dotnet`), passe les mêmes contrôles, puis régénère le client : il doit être identique au client livré. Il est joué sans `auth`, puis avec `forward-auth`, `oidc`, et `oidc` avec `google`. Le scénario `update`, sur un clone du dépôt, crée un front relié au back, change le template dans la variante `api: openapi`, puis vérifie que ce changement arrive par `copier update` sans `--data`. Enfin, chaque valeur non implémentée ou incompatible des questions de liaison est refusée.
