# Architecture — template-react

## Vue d'ensemble

Un template Copier : `copier copy` écrit dans le `frontend/` d'un projet harnessé un front React seul (sans backend), qui passe aussitôt ses contrôles. `copier update` y reporte ensuite les évolutions du template, sans toucher aux fichiers propres à l'app.

| Élément | Rôle |
|---|---|
| `copier.yml` | Questions (`project_name`, `theme`, `port`, `ui_path`), questions cachées (`has_backend`, `api`, `auth`) et leurs refus, fichiers jamais écrasés (`_skip_if_exists`) |
| `template/` | Le contenu copié ; un fichier en `.jinja` reçoit les réponses, les autres sont copiés tels quels |
| `scripts/test.ps1` | Génère un projet par thème dans un dossier temporaire et y lance tous les contrôles |

## Composants

Le front généré suit le module `react` du harness :

- **`src/main.tsx`** : suit le mode sombre du système, lit `/config.js`, puis rend l'app ou la page d'erreur de configuration.
- **`src/app/`** : `App` (fournisseurs de config et d'infobulles, puis le routeur), `router.ts` (page d'erreur par défaut de chaque route, page « introuvable »), le contexte de config (`ConfigProvider`, `useConfig`), `followColorScheme`.
- **`src/routes/`** : la racine (en-tête, pied de page, notifications), l'accueil et le contact. `src/routeTree.gen.ts` en est déduit par le routeur.
- **`src/features/contact/`** : un formulaire react-hook-form et zod, avec son schéma et ses tests, comme modèle de feature.
- **`src/i18n/`** : react-i18next, clés typées ; un espace de noms par feature, plus `common` pour l'enveloppe et les pages de `src/routes/` (propre à l'app) et `app` pour les pages de `src/app/` (suit le template). Les messages de zod en français.
- **`@marblestudio/ui`** : composants et thème, installés en copie locale de `libs` (`file:` injecté) jusqu'à leur publication.

## Données

Pas de backend ni d'API (`api: none`). La seule entrée externe est `/config.js`, validée par zod au démarrage ; l'état de navigation vit dans l'URL, validé par `validateSearch`.

## Décisions

Les décisions importantes sont consignées dans `docs/adr/`, une par fichier. Les choix techniques du front généré sont expliqués dans le README.
