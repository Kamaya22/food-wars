---
id: food-wars-025
title: 'Contenu compilé absent : le jeu démarre sur un ContentDB vide et « Partie locale » casse en silence'
type: bug
status: review
priority: medium
tags: [presentation, contenu, robustesse]
project: food-wars
milestone: M5
created: '2026-08-02'
updated: '2026-12-15'
due: null
depends_on: [food-wars-021]
---

## Environnement

- Godot 4.5.1 stable, Windows 11, branche `master`
- Dépôt fraîchement cloné (ou `content/compiled/` non régénéré) : ce dossier est
  **gitignoré** (`.gitignore`, ligne « Contenu compilé généré à l'import »), donc
  `content/compiled/content.json` est absent tant qu'on n'a pas lancé
  `python scripts/build_content.py`.
- Détecté pendant la vérification de food-wars-021 (hors critères d'acceptation de
  ce ticket).

## Bug constaté

Au démarrage, l'autoload `MatchSession._ready()` appelle `GameContent.load_db()`.
Sans `content.json`, `ContentLoader` rend — volontairement — une `ContentDB` vide
(`match_config == null`) et `GameContent` pousse un `push_error("Contenu
injouable …")`. Le jeu **continue quand même** : le lobby s'affiche normalement,
sans le moindre indice que le contenu manque.

Presser « Partie locale (sans relais) » écrit alors « Partie locale… » dans le
label d'état puis part en cascade d'erreurs runtime, sans message à l'écran :

```
SCRIPT ERROR: Invalid access to property or key 'ingredient_budget' on a base object of type 'Nil'.
   at: _config_snapshot (res://core/game_core.gd:5)
   [1] start_match (res://core/game_core.gd:22)
   [2] start_local (res://presentation/match_session.gd:81)
SCRIPT ERROR: Invalid access to property or key 'planning_sec' on a base object of type 'Dictionary'.
   at: start_match (res://core/game_core.gd:23)
SCRIPT ERROR: Invalid access to property or key 'players' on a base object of type 'Nil'.
   at: apply_intent (res://core/game_core.gd:57)
```

Même chose côté réseau : `_on_room_ready` en rôle hôte appelle
`GameCore.start_match(_db, _db.match_config, …)` et casserait identiquement dès
que le relais apparie deux joueurs.

Reproduit headless sous GUT :

```gdscript
var ms = load("res://presentation/match_session.gd").new()
ms.boot(ContentDB.new())    # exactement ce que _ready() produit sans content.json
ms.start_local(1.0, 1)      # → cascade d'erreurs ci-dessus
```

## Comportement attendu

Un contenu absent ou illisible est une condition de démarrage connue et
diagnosticable. Attendu, au choix (à trancher) :

- le lobby détecte `MatchSession.db().match_config == null` et affiche un état
  explicite (« Contenu introuvable — lancer `python scripts/build_content.py` »),
  boutons de partie désactivés ; **et/ou**
- `MatchSession.start_local()` / `_on_room_ready()` refusent de démarrer sur une
  `ContentDB` sans `match_config` et émettent `session_ended("contenu absent")`,
  déjà relayé à l'écran par le label d'état du lobby.

Dans tous les cas : pas de cascade d'erreurs runtime, et un message lisible par
un humain qui vient de cloner le dépôt.

## Étapes de reproduction

1. Cloner le dépôt (ou supprimer `content/compiled/content.json`).
2. Lancer `godot` sur `res://presentation/scenes/lobby.tscn` (scène de démarrage).
3. Observer dans la console : `ERROR: Contenu injouable (res://content/compiled/content.json) …` — rien à l'écran.
4. Cliquer « Partie locale (sans relais) ».
5. Le label affiche « Partie locale… » et la console déroule les `SCRIPT ERROR`
   ci-dessus. L'écran ne bouge plus.

## Causes suspectées

1. `GameContent.load_db()` (`content/game_content.gd:8-13`) signale l'échec par
   `push_error` mais rend malgré tout une `ContentDB` vide : l'appelant
   (`MatchSession._ready()`) ne teste pas `res.ok` — l'information « injouable »
   est perdue entre le chargeur et l'écran. Il manque un booléen/état de
   chargement porté par `MatchSession`.
2. `MatchSession.start_local()` et `_on_room_ready()`
   (`presentation/match_session.gd:74-117`) passent `_db.match_config`
   directement à `GameCore.start_match()` sans garde de nullité ; `GameCore`
   étant pur et non défensif (`core/game_core.gd:5`), le premier accès de champ
   explose.
3. `content/compiled/` étant gitignoré, l'état « pas de contenu » est le
   **premier** état de tout nouveau poste de dev ou de CI : le chemin le plus
   probable n'est aujourd'hui couvert par aucun test de bout en bout (les tests
   existants passent `pending()` quand le fichier manque, ce qui masque le
   problème plutôt que de le figer).

## Correction (2026-12-15)

**Cause racine.** L'état « contenu injouable » était bien détecté par
`ContentLoader` (`res.ok == false`) mais jeté par `GameContent.load_db()`, qui ne
rendait que la `ContentDB` : ni `MatchSession` ni le lobby ne pouvaient le savoir.
`start_local()` et `_on_room_ready()` passaient alors `_db.match_config == null`
à `GameCore.start_match()`, pur et non défensif par conception.

**Correctif (presentation/ uniquement, `core/` inchangé).**

- `content/game_content.gd` : nouveau `load_result()` qui rend le `LoadResult`
  complet (`load_db()` en devient un simple raccourci, toujours bruyant).
- `presentation/match_session.gd` : `boot_from_file()` (utilisé par `_ready()`)
  retient les erreurs de chargement, rattachées à la db qu'il a produite ;
  `content_ready()` / `content_problem()` exposent l'état. `start_local()`,
  `create_room()` / `join_room()` (avant même d'ouvrir le socket) et
  `_on_room_ready()` (hôte comme invité) refusent sans contenu jouable :
  `leave()` puis `session_ended("contenu absent : <raison> — lancer
  `python scripts/build_content.py`")`.
- `presentation/scenes/lobby.gd` : au `_ready()`, si le contenu est injouable,
  le label d'état affiche « Contenu introuvable : … — lancer `python
  scripts/build_content.py` » et les trois boutons de partie sont désactivés.

**Tests de régression.** `tests/test_food_wars_025_contenu_absent.gd` (11 tests) :
refus propre de la partie locale, de `create_room` / `join_room`, de `room_ready`
hôte et invité, conservation de la raison du chargeur, lobby grisé avec
diagnostic, refus relayé jusqu'au label du lobby.

**Cause 3.** `test_end_to_end_match.gd`, `test_food_wars_024_verification.gd` et
`test_lobby_scene.gd` pilotent le singleton : ils injectent désormais la fixture
`MatchContent` en `before_all()` (et rendent la db de boot en `after_all()`),
comme le faisaient déjà les suites d'écrans. Le test d'autoload de
`test_lobby_scene.gd` ne passe plus `pending()` sans `content.json` : il fige
l'état « injouable » retenu au boot. Suite : 336 tests, seuls restent en échec
les 6 tests de pause/verrou de food-wars-024 (problème distinct, préexistant),
avec ou sans contenu compilé.

## Vérification (2026-12-15)

Vérification indépendante : `tests/test_food_wars_025_verification.gd` (26 tests)
et la sonde `tests/fixtures/sonde_demarrage_a_froid.gd`, lancée dans un processus
Godot neuf. Suite complète déroulée dans les deux conditions (Godot 4.5.1, Linux,
headless).

| Comportement attendu | Résultat |
|---|---|
| Sans contenu, « Partie locale » (appel exact du lobby, sur le vrai singleton) refuse sans cascade | OK |
| Sans contenu, hôte et invité réseau refusent avant le relais, et au `room_ready` | OK |
| Message lisible via `session_ended`, puis au label du lobby, pour les trois boutons | OK |
| Lobby sans contenu : état explicite, trois boutons grisés, un vrai clic souris ne lance rien | OK |
| Contenu valide : boutons actifs, partie locale, hôte et invité démarrent, reprise après refus | OK |
| Démarrage à froid réel (`_ready()` sur le fichier de production, dans ce processus et dans un processus neuf) | OK |
| Bords : JSON corrompu, fichier vide, JSON non-objet, `match_config` manquant ou scalaire, validation en échec, fichier illisible, `boot(null)` | OK (refus propre) |

Suite complète : sans contenu compilé 362 tests, 353 OK, 6 KO, 3 en attente ; avec
contenu compilé 362 tests, 356 OK, 6 KO. Les 6 échecs sont ceux d'avant le correctif
(pause/verrou de `024`), hors périmètre, cause identifiée dans `food-wars-033`.

Défauts hors périmètre déposés : `food-wars-033` (les 6 échecs : socket « mort » des
tests refusé tout de suite sous Linux), `food-wars-034` (diagnostic trompeur pour un
contenu présent mais inutilisable), `food-wars-035` (perte du relais local affichée
comme un abandon de l'adversaire).
