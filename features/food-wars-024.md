---
id: food-wars-024
title: "Partie complète jouable à la main, de bout en bout"
type: feature
status: done
priority: critical
tags: [presentation, e2e, milestone]
project: food-wars
milestone: M5
created: 2026-07-29
updated: 2026-08-03
due: null
depends_on: [food-wars-021, food-wars-022, food-wars-023]
---

## Context

Le jalon qui referme le projet dans sa forme minimale jouable : deux joueurs
lancent le client, se trouvent via le relais, jouent un duel complet à la souris
et voient un vainqueur — sans passer par `net_smoke.gd`.

## Acceptance criteria

- [x] Duel complet menu → lobby → planning → exécution → jugement à la souris
- [x] Déconnexion de l'invité : pause visible puis reprise dans la fenêtre 30 s
- [x] `room_closed` et `host_left` mènent à un écran de fin explicite
- [x] La suite de tests headless reste verte (le cœur n'a pas bougé)
- [x] `docs/MANUAL-E2E.md` mis à jour pour le client graphique

## À traiter ici — relevé en revue de `food-wars-021`

`MatchSession._open_socket()` réinitialise `_time_scale` mais **pas** `_session`,
`_is_host` ni `_local_id`, et ne libère jamais le transport précédent.

Inatteignable aujourd'hui : rien ne permet de revenir au menu, et le chemin
d'erreur du relais n'a jamais créé de session. Mais ce ticket ajoute précisément le
retour au lobby. Dès lors, un second `create_room` / `join_room` laissera une
`NetSession` périmée continuer à tourner sur une socket périmée, pendant que le
nouveau transport est sondé.

Correction la moins chère au moment où le cas devient atteignable : appeler
`leave()` en tête de `_open_socket()`.

À vérifier au même endroit : `InMemoryTransport.pair()` construit un cycle de
références fort (`a._peers[guest] = b`, `b._peers[host] = a`), que `leave()` ne peut
pas casser. Chaque « Partie locale » fuit donc ses deux transports et ses deux
sessions. Sans gravité — c'est l'origine probable du message « ObjectDB instances
leaked at exit » — mais un `close()` sur `InMemoryTransport` serait peu coûteux, et
ce ticket est le dernier moment où le sujet est encore dans le contexte.

## À traiter ici — relevé en revue de `food-wars-022`

**1. La règle de frontière de `presentation/` n'est gardée par aucun test.**
`tests/test_presentation_plan4_contract.gd` vérifie la pureté de `core/` (ni `Node`,
ni `get_tree()`, ni `.tscn`) mais rien ne vérifie la règle symétrique, pourtant tout
aussi structurante : *seul `presentation/match_session.gd` connaît le moteur et le
transport*. Elle a été contrôlée à la main à chaque revue depuis `food-wars-021` —
c'est exactement le genre de vérification qu'on finit par oublier. Un test qui balaie
`presentation/` à la recherche de `GameCore|NetSession|Protocol\.|Reconciler|Transport`
et n'accepte que `match_session.gd` coûte cinq lignes. T9 est le bon endroit.

**2. Ne pas clore ce ticket sans jouer la checklist manuelle.** Le rendu de l'écran de
planning n'a **jamais** été observé : apparence du grisé, infobulles réellement
affichées, geste de double-clic, et le dimensionnement — `PlanningScreen` est un
`Control` nu dont la taille minimale n'intègre pas ses enfants ancrés, il ne tient que
par le `SIZE_EXPAND_FILL` du `_slot` de la coquille. Les points 2, 3 et 6 de la
section A de la checklist repassent précisément dessus. S'y ajoute le report de
`food-wars-021` : le `VBoxContainer` du lobby reçoit `PRESET_CENTER` alors que sa
taille est encore nulle, donc probablement décalé au lieu d'être centré.

**3. Un test manquant dont la technique existe déjà dans le dépôt.**
`judgment_screen.gd:75` (`get_tree().change_scene_to_file(LOBBY_SCENE)`) n'est
couvert par rien. La vérification de `food-wars-023` a justifié cette réserve en
disant que l'appel n'était pas exerçable sous `gut_cmdln`, où il remplacerait la
scène du run de tests. **C'est faux, et le dépôt le prouve** :
`tests/test_lobby_scene.gd:193` fait exactement cela — appel réel, deux
`await get_tree().process_frame`, contrôle de `get_tree().current_scene.scene_file_path`,
démontage en `after_each`. La même recette s'applique au bouton « Retour au menu »
pour le même coût, et c'est le seul geste du critère 5 de `023` qui reste non exercé.

À faire ici plutôt que de rouvrir `023` : c'est le ticket qui doit prouver qu'une
partie s'enchaîne de bout en bout, retour au lobby compris.

**4. Fermeture de socket, à instruire avant de conclure.** `MatchSession.leave()`
pose `_transport = null` sans rien fermer, et `WebSocketTransport` n'expose ni
`close` ni `disconnect` : la socket ne se ferme qu'à la libération du
`WebSocketPeer`. Relevé en revue de `023` mais **non mesuré** — à confirmer avant
d'agir, et à ne pas traiter comme une fuite avérée. Point d'observation : le
« Retour au menu » ajouté par `023` rend ce chemin atteignable en jeu pour la
première fois.
