# template-react

Template Copier du front React (Vite, TypeScript, Biome)

## Spécificités de ce projet

- **Le code de ce dépôt est un template** : `template/` est copié par Copier (`copier.yml`, suffixe `.jinja` pour les fichiers à variables). Ses fichiers suivent les conventions du module `react` comme s'ils vivaient dans `frontend/`.
- **Les contrôles de fin de tour ne voient pas le projet généré** : après une modification, lancer `pwsh -NoProfile -File scripts/test.ps1` (ajouter `-E2E` pour Playwright). Il génère un projet par thème, avec les changements non commités, et y lance lint, types, tests et build. `checks.yml`, qui contrôle les PR de Renovate, le lance sans `-E2E` : le lancer avec avant de fusionner une de ces PR.
- **Un fichier modifié dans un projet généré revient dans `template/`** : le formatage de Biome et `src/routeTree.gen.ts` (réécrit par `pnpm routes`, `typecheck` et `build`) se recopient tels quels. Un fichier `.jinja` se corrige à la main.
- **Les fichiers propres à l'app** (`src/features/`, `src/routes/`, `src/routeTree.gen.ts`, `src/api/` avec `api: openapi`, `src/permissions.ts` avec `auth`, `src/i18n/fr/common.json` et `contact.json`, `public/config.js`) sont dans `_skip_if_exists` : `copier update` ne les écrase pas. Un fichier ajouté à cette famille rejoint la liste. Une clé utilisée par un fichier qui suit le template (`src/app/`) va dans `app.json`, qui n'y est pas : sinon une mise à jour qui l'ajoute casserait `typecheck` dans les apps existantes.
- **`@marblestudio/ui` vient de npm**, à la version déclarée dans `template/package.json.jinja`. Une évolution de `ui` dont le template a besoin se publie d'abord depuis `libs`. Un correctif dans la plage déclarée suffit tel quel ; une version hors de la plage (`0.2.0` pour `^0.1.0`) demande de monter celle du template.
- **L'image se construit depuis `frontend/` seul et n'embarque jamais `public/config.js`** (`.dockerignore`) : celui du poste dit `local`. Un environnement qui oublie le sien doit afficher l'erreur de configuration. Les logs de `nginx.conf` restent sans paramètres d'URL : avec `oidc`, le retour de connexion y porte son code. Les source maps restent dans l'image, sans lien vers elles (`sourcemap: 'hidden'`), et `nginx.conf` ne les sert jamais : elles contiennent le code source. `scripts/test.ps1` vérifie les trois.
- **`src/api/generated/` est le client qu'Orval génère depuis le `openapi.json` de template-dotnet** (`api: openapi`), recopié tel quel depuis un projet généré (`pnpm api:generate`). Une évolution de l'exemple de template-dotnet s'accompagne de sa régénération : le scénario `openapi` de `scripts/test.ps1` refuse tout écart avec le dernier tag de template-dotnet, pour chaque valeur d'`auth`. Les fichiers que `auth` change existent en deux versions, choisies par leur nom (`{% if auth != 'none' %}contact.ts{% endif %}`).
- **`auth` ne change rien quand il vaut `none`** : tout ce qu'il ajoute est sous condition. Ce qui suit le template (`src/app/auth/`) ne dépend que de `Users.Impersonate`, permission de `MarbleStudio.Hosting` ; celles de l'app restent dans `src/permissions.ts` et les routes.
- **`auth: oidc` sans `oidc` dans `/config.js`, c'est le mode local** (pas de page de connexion) : `OidcContext` est alors nul. Tout ce qui connecte ou déconnecte passe par lui (`useSignInAgain`, `UserMenu`), et seul `getAccessToken` utilise le jeton de renouvellement.
- **Questions de liaison** (`has_backend`, `api`, `back_port`, `auth`, `google`) : chaque valeur non implémentée est refusée par son `validator`. Implémenter une valeur, c'est lever ce refus dans la même PR, et l'ôter de la liste des valeurs refusées de `scripts/test.ps1`. **Elles restent enregistrées, jamais `when: false`** : Copier cache une telle question même passée par `--data`, et rend alors l'ancienne et la nouvelle version de sa fusion avec sa valeur par défaut. Une mise à jour perdrait des changements sans signal, et `update-project.ps1` de `services` refuse ces projets. Seul un `when` qui dépend d'une réponse enregistrée est sans risque (`back_port` avec `has_backend`, `google` avec `auth`). Le scénario `update` de `scripts/test.ps1` le vérifie.

## Conventions communes

Ce fichier appartient au projet. Les règles communes à tous les projets sont importées ci-dessous et gérées par le harness : ne pas les recopier ici.

@.harness/conventions/core.md
