---
id: food-wars-021
title: "Scènes de lobby — menu, créer / rejoindre une room par code"
type: feature
status: done
priority: high
tags: [presentation, lobby, godot]
project: food-wars
milestone: M5
created: 2026-07-29
updated: 2026-08-02
due: null
depends_on: [food-wars-020]
---

## Context

Première scène jouable : ce que `scripts/net_smoke.gd` fait en ligne de commande
(`host` / `join <CODE>`), mais à la souris. Point d'entrée du jeu.

## Acceptance criteria

- [x] Scène de menu principal, définie comme scène de démarrage du projet
      → `presentation/scenes/lobby.tscn`, `project.godot: run/main_scene`
- [x] Héberger une partie : affiche le code de room reçu du relais
      → `MatchSession.create_room(url)` relaie `WebSocketTransport.room_created`
        vers `lobby.gd::_on_room_created` → « Code de room : XXXX — en attente
        de l'adversaire »
- [x] Rejoindre une partie : saisie du code, erreurs affichées (`error{reason}`)
      → champ `CODE` + `MatchSession.join_room(code, url)` ; `relay_error` est
        relayé en `session_ended("relais : <reason>")` et affiché par le label
        d'état
- [x] Passage à la scène de match sur `room_ready`
      → `room_ready` → `MatchSession._on_room_ready` → `match_started` →
        `change_scene_to_file(match.tscn)`
- [x] États de connexion visibles (connexion, attente du pair, échec)
      → label d'état du lobby : « Connexion au relais… », « Code de room : … —
        en attente de l'adversaire », « Match démarré (hôte/invité) »,
        « Session terminée : … »

## Réalisation (2026-08-02)

Tâches T1 à T4 du plan 4. Suite : **180 verts** (170 au départ de ce ticket + 10).
Les cumuls annoncés par le plan sont tombés juste à chaque tâche.

| Tâche | Commit | Apport |
|---|---|---|
| T1 | `5f1f629` | `GameContent.load_db()` — premier chemin de chargement du contenu compilé en production ; jusqu'ici seule la fixture de test `MatchContent` existait |
| T2 | `f3fd16d` | `NetSession.events_produced` — l'hôte diffusait ses événements puis les jetait, l'invité les recevait : asymétrie levée, strictement additif |
| T3 | `7e9f241` | autoload `MatchSession` — session, façade `view()`/`submit()`, seule boucle de frame du projet |
| T4 | `6082df5` | `lobby.tscn` + coquille `match.tscn` + `run/main_scene` |

**Frontière vérifiée** : `grep -rln "GameCore\|NetSession\|Protocol\.\|Reconciler\|Transport" presentation/`
ne remonte que `presentation/match_session.gd`. `grep -rn "extends Node\|get_tree\|\.tscn" core/`
est muet — `core/` n'a pas été touché.

**Deux écarts avec le plan, corrigés en le durcissant :**

1. T1 annonçait que le `push_error` du chemin d'erreur ne ferait pas échouer GUT.
   Faux en GUT 9.5, qui échoue sur toute erreur non déclarée. Le test utilise
   `assert_push_error("Contenu injouable")` : l'échec bruyant devient une
   assertion, donc rendre le chargement silencieux casserait le test. Contrainte
   remontée dans les contraintes globales du plan.
2. Le test de contrat qui affirmait que le nom `events_produced` était libre a été
   **inversé** par T2, pas supprimé : il fige désormais que le signal existe et que
   rien d'existant n'a été écrasé. C'était prévu par l'étape 5 de la tâche.

**Non démontré ici, et c'est important pour la vérification :** la suite headless
couvre la logique de `MatchSession` (dont un match local complet jusqu'à `FINISHED`
avec vainqueur), mais **pas le câblage des scènes**. Trois des cinq critères — code
de room affiché, erreurs du relais, états de connexion — passent par le relais et ne
sont réellement démontrés qu'à l'écran, avec le relais Node qui tourne. L'étape 6 de
T4 (`godot` sans `--headless`) reste à dérouler.

## Vérification (2026-08-02)

Le trou signalé ci-dessus est comblé : `tests/test_lobby_scene.gd` (**16 tests
neufs**) relie les deux bouts sans écran ni relais. Suite : **196 verts**
(180 + 16), aucun code de production modifié.

La méthode, en deux moitiés :

* **moitié transport** — les vraies trames de contrôle du relais Node sont
  injectées dans `WebSocketTransport._dispatch()` (`{"t":"created","code":…}`,
  `{"t":"room_ready",…}`, `{"t":"error","reason":…}`), comme le fait déjà
  `tests/test_websocket_transport.gd` ;
* **moitié scène** — `lobby.tscn` et `match.tscn` sont instanciées en vrais nœuds
  sous GUT (`add_child_autofree`, donc `_ready()` → `_build()`), les boutons sont
  retrouvés par leur libellé et pressés (`pressed.emit()`), et l'assertion porte
  sur le **texte du Label d'état**.

| Critère | Comment il est démontré | Verdict |
|---|---|---|
| Scène de menu = scène de démarrage | `run/main_scene` lu dans `ProjectSettings` + la scène s'instancie avec ses trois boutons, son champ `CODE` et son label d'état dans l'arbre | vert |
| Héberger : code de room affiché | bouton « Créer une room » → `_pending_control == {"t":"create"}` ; `_dispatch('{"t":"created","code":"WOK7"}')` → label = « Code de room : WOK7 — en attente de l'adversaire » | vert |
| Rejoindre : code saisi + `error{reason}` | `"  wok7  "` saisi → `{"t":"join","code":"wok7"}` (nettoyage compris) ; `room_full` / `bad_request` / `unknown_code` → « Session terminée : relais : … » | vert |
| Passage à `match.tscn` sur `room_ready` | `room_ready` hôte **et** invité sur une instance isolée (rôle, `local_id`, phase `PLANNING`, graine du relais) ; côté scène, après `match_started` le `current_scene` de l'arbre **est** `res://presentation/scenes/match.tscn`, et la coquille réagit à `view_updated` (« EXÉCUTION — 13 s ») | vert |
| États de connexion visibles | séquence complète sur un même lobby : `""` → « Connexion au relais… » → « Code de room : ABCD — en attente de l'adversaire » → « Session terminée : relais : room_full » ; plus `session_ended("host_disconnected")` | vert |

**Les nouveaux tests mordent** (vérifié par mutation) : couper
`t.room_created.connect(…)` dans `match_session.gd`, neutraliser
`change_scene_to_file` et vider `_on_session_ended` fait tomber 6 tests du nouveau
fichier. Et la seule coupure de `t.room_created.connect(…)`, passée sur la suite
**entière**, ne fait échouer que `test_lobby_scene.gd` : les 180 tests précédents
restent verts. Le trou était bien réel.

Autres points contrôlés :

* autoload `MatchSession` déclaré **actif** (`*res://presentation/match_session.gd`),
  nœud présent sous `/root`, `db()` non nul ;
* `events_produced` strictement additif : les 3 tests neufs, le test de contrat
  inversé, et les 12 tests `NetSession` préexistants passent tous ;
* `GameContent.load_db()` sur fichier absent **et** sur JSON illisible rend une
  `ContentDB` non nulle et vide, avec `push_error` capturé par `assert_push_error` ;
* frontière : `presentation/` ne remonte que `match_session.gd`, `core/` reste muet ;
* l'autoload instancié à chaque run **ne déstabilise pas la suite** : sans
  `content.json`, le `push_error` de boot arrive avant le moniteur d'erreurs de GUT
  et la suite reste verte (4 tests en `pending`) ; `leave()` remet vue, rôle,
  `local_id` et transport à zéro entre les tests.

**Reste non vérifiable headless** (et donc toujours du ressort de l'étape 6 de T4,
`godot` sans `--headless`) : le rendu visuel proprement dit — que le label et les
boutons soient réellement lisibles et à l'écran (taille, ancrages, thème), les
clics souris réels, et l'ouverture effective du socket vers le relais Node
(`send_text` sur une connexion ouverte). Ce qui est prouvé ici, c'est que la trame
que le lobby **veut** envoyer est la bonne, et que toute trame reçue du relais
arrive intacte jusqu'au texte affiché.

**Défaut hors périmètre relevé → `food-wars-025`** (bug, backlog) : `content/compiled/`
étant gitignoré, un dépôt fraîchement cloné démarre sur une `ContentDB` vide sans
rien dire à l'écran, et « Partie locale » part en cascade de `SCRIPT ERROR` dans
`GameCore.start_match` (`match_config == null`). Sans rapport avec les critères de
ce ticket.
