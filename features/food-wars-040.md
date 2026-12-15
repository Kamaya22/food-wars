---
id: food-wars-040
title: "Libellés de diagnostic du contenu hors lobby : « Contenu injouable » en console pour un fichier absent, « contenu absent : » dans session_ended pour un fichier présent"
type: bug
status: backlog
priority: low
tags: [contenu, presentation, diagnostic]
project: food-wars
milestone: M5
created: '2026-12-15'
updated: '2026-12-15'
due: null
depends_on: [food-wars-034]
---

## Contexte

Relevé pendant la vérification IVVQ groupée du lot backlog du 2026-12-15 (smoke
E2E réel, `scripts/net_smoke.gd` sans `content/compiled/`), et dans la revue de
`food-wars-034` (« À traiter dans un ticket séparé », jamais ouvert).

`food-wars-034` a rendu exacts le **texte** de `content_problem()` et le
**préfixe du lobby** (« Contenu introuvable » si absent, « Contenu injouable »
sinon) : ses critères tiennent, vérifiés sur `master` intégré. Deux autres
libellés, hors de ses critères, disent toujours l'inverse de la nature de l'échec.

## Environnement

- Godot 4.5.1 stable, headless, Linux
- Branche `verif/backlog-2026-12-15`, depuis `master` à `c7ccf70`

## Bug constaté

1. **Console** — `content/game_content.gd::load_result` pousse pour tout échec :
   `Contenu injouable (res://content/compiled/content.json) : ["fichier introuvable : …"] — lancer `python scripts/build_content.py``.
   Pour un fichier absent, la console dit « injouable » là où le lobby dit
   « introuvable ». Visible au démarrage de chaque processus sur un clone frais,
   y compris `scripts/net_smoke.gd`, qui n'utilise pourtant pas ce contenu.
2. **Motif de `session_ended`** — `MatchSession.CONTENT_MISSING_REASON` vaut
   « contenu absent » pour tout refus (`presentation/match_session.gd:20`, `:92`) :
   un fichier illisible ou invalide part en « contenu absent : lecture
   impossible : … ». Peu visible (le lobby grise les boutons dès que le contenu
   est injouable ; le motif n'atteint l'écran que par `_on_room_ready`).

## Comportement attendu

Le même vocabulaire partout : « introuvable / absent » seulement pour un contenu
manquant, « injouable » pour un contenu trouvé mais inutilisable — choisi à
partir de `ContentLoader.Failure`, jamais en analysant le texte.

## Reproduction

1. Clone frais (`content/compiled/` absent), lancer
   `godot --headless -s scripts/net_smoke.gd -- host ws://localhost:8080`.
2. La première ligne d'erreur dit « Contenu injouable (…) : fichier introuvable ».
3. Pour (2) : `MatchSession.boot_from_file(<fichier chmod 000>)`, puis
   `_on_room_ready(...)` → `session_ended("contenu absent : lecture impossible : …")`.

## Causes suspectées

1. Le `push_error` de `GameContent.load_result` date de 025 ; 034 n'en a changé
   que le remède.
2. `CONTENT_MISSING_REASON` a été écrit pour le seul cas du clone frais (025).
3. Cinq fichiers de tests figent `assert_push_error("Contenu injouable")`
   (`test_lobby_scene.gd`, `test_game_content.gd`, `test_food_wars_025_*.gd`,
   `test_food_wars_034_diagnostic.gd`) : les ajuster avec le libellé.

## Acceptance criteria

- [ ] Le `push_error` de chargement distingue absent / illisible / invalide
- [ ] Le motif de `session_ended` d'un refus ne dit « absent » que pour un contenu
      manquant
- [ ] Les tests qui figent ces libellés sont mis à jour, la suite reste verte
