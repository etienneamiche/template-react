# template-react

Template Copier du front React (Vite, TypeScript, Biome)

## Spécificités de ce projet

- **Le code de ce dépôt est un template** : `template/` est copié par Copier (`copier.yml`, suffixe `.jinja` pour les fichiers à variables). Ses fichiers suivent les conventions du module `react` comme s'ils vivaient dans `frontend/`.
- **Les contrôles de fin de tour ne voient pas le projet généré** : après une modification, lancer `pwsh -NoProfile -File scripts/test.ps1` (ajouter `-E2E` pour Playwright). Il génère un projet par thème, avec les changements non commités, et y lance lint, types, tests et build.
- **Un fichier modifié dans un projet généré revient dans `template/`** : le formatage de Biome et `src/routeTree.gen.ts` (réécrit par `pnpm routes`, `typecheck` et `build`) se recopient tels quels. Un fichier `.jinja` se corrige à la main.
- **Les fichiers propres à l'app** (`src/features/`, `src/routes/`, `src/routeTree.gen.ts`, `src/i18n/fr/common.json` et `contact.json`, `public/config.js`) sont dans `_skip_if_exists` : `copier update` ne les écrase pas. Un fichier ajouté à cette famille rejoint la liste. Une clé utilisée par un fichier qui suit le template (`src/app/`) va dans `app.json`, qui n'y est pas : sinon une mise à jour qui l'ajoute casserait `typecheck` dans les apps existantes.
- **`@marblestudio/ui` vient de npm**, à la version déclarée dans `template/package.json.jinja`. Une évolution de `ui` dont le template a besoin se publie d'abord depuis `libs`. Un correctif dans la plage déclarée suffit tel quel ; une version hors de la plage (`0.2.0` pour `^0.1.0`) demande de monter celle du template.
- **Questions cachées** (`has_backend`, `api`, `auth`) : chaque valeur non implémentée est refusée par son `validator`. Implémenter une valeur, c'est lever ce refus dans la même PR, et l'ôter de la liste des valeurs refusées de `scripts/test.ps1`. Avec `when: false`, Copier ne mémorise pas ces réponses : à chaque `copier update`, elles reviennent à leur valeur par défaut si `--data` ne les redonne pas. Le jour où une valeur autre que celle par défaut existe, `services` doit les repasser à chaque mise à jour.

## Conventions communes

Ce fichier appartient au projet. Les règles communes à tous les projets sont importées ci-dessous et gérées par le harness : ne pas les recopier ici.

@.harness/agents/core.md
