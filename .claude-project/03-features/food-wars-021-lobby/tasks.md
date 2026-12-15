# food-wars-021 — Scènes de lobby

Source : `docs/superpowers/plans/2026-08-02-food-wars-plan4-couche-presentation.md`,
tâches **T1 à T4**. Chaque tâche finit par une suite verte et un commit.

Point de départ : **150 tests** verts.

## Critères d'acceptation du ticket → tâches du plan

| Critère | Couvert par |
|---|---|
| Scène de menu principal, scène de démarrage du projet | T4 (`lobby.tscn` + `run/main_scene`) |
| Héberger : afficher le code de room reçu du relais | T3 (`create_room` + signal `room_created`) → T4 (affichage) |
| Rejoindre : saisie du code, erreurs `error{reason}` affichées | T3 (`join_room` + relais de `relay_error`) → T4 |
| Passage à la scène de match sur `room_ready` | T3 (`match_started`) → T4 (changement de scène) |
| États de connexion visibles (connexion, attente, échec) | T4 (label d'état piloté par les signaux de T3) |

## T1 — `GameContent.load_db()` : chargement du contenu de production

- [x] Écrire `tests/test_game_content.gd` (2 tests) et vérifier qu'il échoue
- [x] Écrire `content/game_content.gd` (`class_name GameContent`, `CONTENT_PATH`)
- [x] `godot --headless --import` puis test ciblé vert
- [x] Suite complète : **152** verts
- [x] Commit `5f1f629`

**Écart avec le plan** : T1 étape 4 annonçait que le `push_error` attendu ne ferait
pas échouer GUT. Faux en GUT 9.5 — toute erreur non déclarée fait échouer le test.
Résolu par `assert_push_error("Contenu injouable")`, ce qui vaut mieux que la
tolérance décrite. Reporté dans les contraintes globales du plan (commit `b1b672d`).

> **Note** : les cumuls attendus ci-dessous ont changé avec `b1b672d` (T5 et T7
> gagnent des tests). Nouveaux cumuls : 152 · 155 · 162 · 162 · 179 · 179 · 198.
> T1 à T4 — donc ce ticket — sont inchangés.

## T2 — `NetSession.events_produced` : l'hôte voit ses propres événements

- [x] Écrire les cas additifs dans `tests/test_net_session.gd` (3 tests), vérifier l'échec
- [x] Ajouter le signal + l'émission dans `_broadcast` (hôte) et `KIND_EVENTS` (invité),
      uniquement si la liste est non vide
- [x] **Inverser** `test_events_produced_serait_bien_un_ajout_strictement_nouveau` dans
      `tests/test_presentation_plan4_contract.gd` — T2 rend son assertion caduque
      par construction ; ne pas le supprimer
- [x] Suite complète : **155** verts (le changement doit rester strictement additif)
- [x] Commit

## T3 — autoload `MatchSession` : session + boucle de frame

- [x] Écrire `tests/test_match_session.gd` (7 tests), vérifier l'échec
- [x] Écrire `presentation/match_session.gd` — **sans** `class_name` (collision autoload)
- [x] Vérifier la boucle de frame : `_transport.poll(d)` **avant** le garde `_session == null`
- [x] Suite complète : **162** verts
- [x] Commit

## T4 — `lobby.tscn` + coquille `match.tscn` + configuration du projet

- [x] `presentation/scenes/lobby.tscn` + `lobby.gd` : Local / Créer / Rejoindre,
      champ de code, champ d'URL, label d'état
- [x] `presentation/scenes/match.tscn` + `match.gd` : coquille (phase, minuteur,
      bandeau, emplacement d'écran)
- [x] `project.godot` : autoload `MatchSession` + `run/main_scene` = lobby
- [x] Suite complète : **162** verts (aucun test nouveau — les scènes sont du câblage)
- [x] Vérification de frontière :
      `grep -rln "GameCore\|NetSession\|Protocol\.\|Reconciler\|Transport" presentation/`
      ne doit remonter que `presentation/match_session.gd`
- [x] Vérification de pureté : `grep -rn "extends Node\|get_tree\|\.tscn" core/` muet
- [x] Commit

## Sortie

Quand les 5 critères du ticket sont satisfaits → `status: testing`, puis `/verify food-wars-021`.

## Journal d'exécution

| Tâche | Commit | Suite |
|---|---|---|
| T1 — `GameContent.load_db()` | `5f1f629` | 152 → puis 170 après recalage de la référence |
| T2 — `NetSession.events_produced` | `f3fd16d` | 173 |
| T3 — autoload `MatchSession` | `7e9f241` | 180 |
| T4 — lobby + coquille + `project.godot` | `6082df5` | 180 |

Les cumuls annoncés par le plan (170 · 173 · 180 · 180) sont tombés juste à chaque
tâche.

**Reste à faire par un humain** : l'étape 6 de T4, la vérification manuelle à
l'écran (`godot` sans `--headless`). Elle ne peut pas être automatisée ici, et
trois des cinq critères du ticket — code de room affiché, erreurs du relais,
états de connexion — ne sont réellement démontrés qu'avec un relais qui tourne.
