# template-react

Template [Copier](https://copier.readthedocs.io/) du front React de l'écosystème `services`. Il génère dans `frontend/` un front qui démarre, passe ses contrôles et suit les conventions du module `react` du harness.

## Générer un front

Prérequis : le dépôt `libs` cloné à l'emplacement donné par `ui_path`, et `@marblestudio/ui` compilé (`pnpm build:ui` dans `libs/node`). Sans son `dist/`, la copie installée dans l'app est incomplète.

Depuis la racine d'un projet qui a reçu le harness avec le module `react` :

```powershell
copier copy <chemin-ou-url-de-template-react> frontend
cd frontend
pnpm install
pnpm dev
```

Le front lit sa config Biome dans `../.harness/modules/react/biome.json` : il vit dans le `frontend/` d'un projet harnessé, pas seul.

Plus tard, `copier update` dans `frontend/` reporte les évolutions du template. Les fichiers propres à l'app ne sont jamais écrasés : `src/features/`, `src/routes/`, `src/routeTree.gen.ts`, les traductions `common.json` et `contact.json` et `public/config.js`. Les textes des pages de `src/app/` sont dans `app.json`, qui suit le template.

## Options

| Question | Valeurs | Effet |
|---|---|---|
| `project_name` | minuscules, chiffres, tirets | Nom du paquet (`<nom>-frontend`) et de l'app à l'écran. Par défaut, le dossier parent |
| `theme` | `tech` · `app` · `spare` | Le seul thème de `@marblestudio/ui` importé, et `data-theme` dans `index.html`. Fixé à la création |
| `port` | entier | Port de `pnpm dev` et `pnpm preview` (5173 par défaut) |
| `ui_path` | chemin | Dossier `node/ui` du dépôt `libs` (par défaut `../../libs/node/ui`) |

Les questions cachées `has_backend`, `api` et `auth` relient les briques entre elles ; elles sont passées par `--data`. Seules `has_backend: false`, `api: none` et `auth: none` existent pour l'instant : une autre valeur est refusée. Copier ne les mémorise pas : `copier update` les reprend de `--data`, sinon de leur valeur par défaut.

## Ce qui est généré

```
frontend/
├── e2e/                   parcours Playwright, contrôlés par axe
├── public/config.js       la config de l'environnement, lue avant l'app
└── src/
    ├── app/               fournisseurs, routeur, pages d'erreur, suivi du mode sombre
    ├── routes/            une route par fichier (accueil, contact)
    ├── features/contact/  un formulaire d'exemple, son schéma et ses tests
    ├── shared/            ui/, lib/, hooks/ : ce que les features partagent
    ├── i18n/fr/           un fichier de traduction par feature
    └── config.ts          lecture et validation de /config.js
```

L'accueil mène au formulaire de contact : c'est un exemple vivant des conventions (route, paramètre d'URL typé, formulaire, traductions, tests), à remplacer par la première vraie feature.

| Commande | Rôle |
|---|---|
| `pnpm dev` | Serveur de développement |
| `pnpm lint` · `pnpm lint:fix` | Biome, avertissements compris |
| `pnpm typecheck` | TypeScript, après avoir réécrit l'arbre des routes |
| `pnpm routes` | Réécrit `src/routeTree.gen.ts` depuis `src/routes/` |
| `pnpm test` · `pnpm coverage` | Vitest et Testing Library ; la couverture, affichée sans seuil, dans `coverage/` |
| `pnpm build` · `pnpm preview` | Build de production, puis servi en local |
| `pnpm test:e2e` | Playwright sur le build, en clair et en sombre, port libre requis (une fois : `pnpm exec playwright install chromium`) |

## Choix techniques

- **Vite et React 19 avec le React Compiler** : démarrage instantané, et pas de `useMemo` ni `useCallback` écrits à la main, le compilateur s'en charge.
- **TypeScript strict avec `noUncheckedIndexedAccess`** : un accès à un tableau ou un dictionnaire peut être `undefined`, le compilateur oblige à le traiter.
- **TanStack Router**, routes en fichiers : les liens et les paramètres sont typés, une route qui n'existe pas ne compile pas. `src/routeTree.gen.ts` est réécrit depuis `src/routes/` par `typecheck` et `build` (le CLI du routeur, avant `tsc`) et par le plugin de Vite pendant `dev` : une route ajoutée compile sans lancer le serveur. Il est versionné, donc présent dès le clone.
- **État de l'URL par `validateSearch` et zod**, sans bibliothèque de plus : le routeur valide déjà ses paramètres, une valeur inconnue est ignorée au lieu de casser la page (`/contact?subject=…`).
- **react-hook-form et zod via le `Form` de `@marblestudio/ui`** : un schéma par formulaire, dans `<feature>.schema.ts`, des messages traduits, et des champs reliés à leur libellé, leur aide et leur erreur pour les lecteurs d'écran.
- **react-i18next, un espace de noms par feature, clés typées** : une clé absente ne compile pas. Le français seul pour commencer ; une langue de plus ne demande que des fichiers.
- **Config dans `/config.js`, validée par zod au démarrage** : la même image sert tous les environnements, seul ce fichier change. Une config invalide affiche une page d'erreur claire, qui nomme le champ en cause avec le message de zod en français.
- **Mode sombre suivi depuis le système** : `followColorScheme` pose la classe `dark` de `@marblestudio/ui` selon `prefers-color-scheme`. Le choix manuel viendra avec le sélecteur de palette.
- **Erreurs** : une page d'erreur par défaut pour chaque route et une page « introuvable », sans trace technique à l'écran.
- **`@marblestudio/ui` installé en copie locale de `libs`** (`file:` et `injected`) jusqu'à sa publication sur npm : React et les autres dépendances partagées viennent de l'app, en un seul exemplaire, sans réglage de Vite ou Vitest. Un lien (`link:`) chargerait aussi le React de `libs`, et les hooks casseraient dans les tests. Limite : le lockfile pointe hors du dépôt, donc une CI ou une image de l'app ne peut pas l'installer avant la publication. Après une modification de `ui`, `pnpm build:ui` dans `libs/node`, puis `pnpm install` dans `frontend/`.
- **Vitest, Testing Library et Playwright avec axe** : Vitest reprend la config de Vite, React Compiler compris, pour tester le code tel qu'il sera livré. Les composants sont testés comme un utilisateur les voit (rôles, textes), et le parcours critique est contrôlé par axe dans les deux modes.

Le build tient en un paquet d'environ 170 ko compressés, surtout React DOM et zod, que la config charge au démarrage ; Vite le signale au-delà de 500 ko non compressés.

## Faire évoluer le template

```powershell
pnpm --dir ../libs/node build:ui
pwsh -NoProfile -File scripts/test.ps1 -E2E
```

`scripts/test.ps1` génère un projet par thème dans un dossier temporaire, avec les changements non commités, puis lance lint, types, tests, build et, avec `-E2E`, Playwright. Il vérifie aussi qu'une route ajoutée passe `typecheck` sans serveur de dev, et que chaque valeur non implémentée des questions cachées est refusée.
