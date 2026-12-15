---
id: food-wars-035
title: 'Perte de la connexion locale au relais affichée comme « L''adversaire ne s''est pas reconnecté dans la fenêtre de 30 s »'
type: bug
status: done
priority: low
tags: [reseau, presentation, diagnostic]
project: food-wars
milestone: M5
created: '2026-12-15'
updated: '2026-12-15'
due: null
depends_on: [food-wars-024]
---

## Context

Relevé en examinant les six échecs de `food-wars-033`, pendant la vérification de
`food-wars-025` (HEAD `592af63`). Distinct de `033` : là-bas le problème est le
banc de test ; ici c'est le message que voit un joueur réel.

## Environnement

- Godot 4.5.1 stable, headless, Linux
- Branche `fix/food-wars-025`, HEAD `592af63`

## Observé vs attendu

Quand le socket **local** vers le relais passe à `STATE_CLOSED` après l'appariement
(relais arrêté, réseau coupé, refus de connexion), `WebSocketTransport.poll()`
(`net/websocket_transport.gd:67-69`) émet `peer_disconnected(opponent_id)` : la
perte de NOTRE lien est présentée comme le départ de l'ADVERSAIRE. Côté hôte,
`NetSession._on_peer_disconnected` (`net/net_session.gd:130-135`) émet
`session_aborted("peer_lost")`, que la coquille de match traduit
(`presentation/scenes/match.gd:18-20`, `END_REASONS`) par :

> L'adversaire ne s'est pas reconnecté dans la fenêtre de 30 s.

Observé (sonde jetable, socket vers `ws://127.0.0.1:9` refusé) : `session_ended`
reçoit `"peer_lost"` **dès la première frame**, sans aucune fenêtre de 30 s.

Attendu : un message qui dit que la connexion au relais est perdue (par exemple
« Connexion au relais perdue »), distinct de l'expiration de la fenêtre de
reconnexion de l'adversaire annoncée par le relais (`room_closed`).

## Reproduction

1. Lancer le relais, créer une room, la faire rejoindre par une seconde instance.
2. Pendant la partie, arrêter le relais (ou couper le réseau de l'hôte).
3. L'hôte voit immédiatement « L'adversaire ne s'est pas reconnecté dans la fenêtre
   de 30 s. ».

Variante headless : `MatchSession.create_room("ws://127.0.0.1:9")`, injecter
`{"t":"room_ready","role":"host","seed":1,"opponent_id":"guest"}` dans
`MatchSession._transport._dispatch`, puis `MatchSession._process(0.016)` sous Linux.

## Causes suspectées

1. `WebSocketTransport` réutilise `peer_disconnected` pour la fermeture de son propre
   socket, faute d'un signal « transport perdu » dédié.
2. `NetSession` ne distingue que deux raisons terminales (`host_disconnected`,
   `peer_lost`), toutes deux formulées du point de vue du pair.
3. La table des messages de la coquille de match a été écrite pour les trames du
   relais (`peer_left` / `room_closed`), pas pour la perte du relais lui-même.

## Acceptance criteria

- [x] La fermeture du socket local après appariement produit une raison distincte de
      `peer_lost`, et un message qui parle du relais
- [x] `room_closed` (expiration de la fenêtre de 30 s) garde son message actuel
- [x] Test de régression qui ferme le socket local et vérifie le texte affiché

## Correction (2026-12-15)

**Cause racine.** `WebSocketTransport.poll()` signalait la fermeture de son propre
socket par `peer_disconnected(opponent_id)`, le signal du départ de l'adversaire.
`NetSession` n'avait aucun moyen de distinguer les deux cas : l'hôte en tirait
`peer_lost` (« …fenêtre de 30 s »), et l'invité `host_disconnected` (« L'hôte a
quitté la partie. »), tout aussi faux, ce que les tests ont confirmé.

**Correctif.**
- `net/i_transport.gd` : nouveau signal `transport_lost()`, qui signifie « notre
  propre lien est tombé ». `peer_disconnected` reste réservé au départ du pair.
- `net/websocket_transport.gd` : la branche `STATE_CLOSED` de `poll()` émet
  `transport_lost` (après `room_ready` seulement, comme avant) au lieu de
  `peer_disconnected`. Le changement tient en une ligne, et l'ordre
  émission / `_peer = null` n'a pas bougé : rien n'est changé pour food-wars-036.
  `host_left` et `room_closed` émettent toujours `peer_disconnected`.
- `net/in_memory_transport.gd` : `drop()` est inchangé (départ du pair) ; nouveau
  helper de test `emit_transport_lost()`.
- `net/net_session.gd` : les deux rôles écoutent `transport_lost`, qui donne la
  raison terminale `relay_lost`.
- `presentation/scenes/match.gd` : `END_REASONS["relay_lost"]` =
  « Connexion au relais perdue. ». Les messages de `peer_lost` et
  `host_disconnected` sont inchangés.

**Tests.** `tests/test_food_wars_035_relais_perdu.gd` (11 tests) : vrai
`WebSocketTransport` fermé par `SilentRelay.stop()` (signal du transport ;
coquille de match côté hôte puis côté invité, avec le texte affiché),
`room_closed` et `host_left` qui gardent leur raison et leur message, `peer_left`
qui reste une pause, `drop()` en mémoire qui reste `peer_lost` /
`host_disconnected`, et aucune annonce avant l'appariement. Les deux assertions de
033 qui figeaient l'ancien enchaînement (`peer_lost` sur fermeture du socket) passent
à `relay_lost`.

Hors périmètre : une fermeture du socket AVANT `room_ready` n'est toujours annoncée
à personne, le lobby attend donc sans fin. Comportement inchangé.

## Vérification

Vérification IVVQ regroupée en fin de lot (run backlog du 2026-12-15) : le ticket
passe directement en revue de code.

## Revue (2026-12-15)

Verdict : **validé → done**. Revue de `git diff master...HEAD` (HEAD `4a9dada`).

**Critères d'acceptation.**
- [x] Socket local fermé après `room_ready` → `transport_lost` → `relay_lost` →
      « Connexion au relais perdue. », pour l'hôte ET pour l'invité (plus de
      `host_disconnected` mensonger côté invité).
- [x] `room_closed` → `peer_disconnected` → `peer_lost` → message de la fenêtre de
      30 s inchangé ; `host_left` → `host_disconnected` inchangé ; `peer_left` reste
      une pause.
- [x] Régression : vrai `WebSocketTransport` fermé par `SilentRelay.stop()`, texte de
      l'écran de fin vérifié dans la coquille. Contre-épreuve faite : avec l'ancien
      `net/websocket_transport.gd`, 3 des 11 tests de 035 échouent (transport, hôte,
      invité).

**Points vérifiés.**
- Consommateurs : seul `NetSession` écoute `peer_disconnected` (deux rôles) ; les deux
  rôles écoutent `transport_lost`. `match_session.gd` relaie `session_aborted` tel quel ;
  `lobby.gd` affiche la raison brute ; `scripts/net_smoke.gd` n'écoute aucune fin de
  session (inchangé). Aucun test ne s'appuyait sur `host_disconnected` venu d'une
  fermeture de socket ; `test_net_session.gd` (drop → `peer_lost`/`host_disconnected`)
  et `test_websocket_transport.gd` (`room_closed` → `peer_disconnected`) intacts.
- 033 : les deux assertions gardent leur intention (le socket tombé clôt la session) et
  figent désormais la bonne raison ; ce n'est pas un affaiblissement.
- Coquille : `relay_lost` passe par `_on_session_ended`, qui pose `_ended` comme pour
  les autres raisons. Aucune pause/reprise ne peut suivre : `_peer` est nul, `poll()`
  n'émet plus rien.
- `ITransport` : les signaux sont hérités de la classe de base ; les deux
  implémentations ont donc `transport_lost` sans le redéclarer.
- food-wars-036 : ordre émission / `_peer = null` inchangé ; un gestionnaire qui
  appelle `leave()` fait `close()` (peer nul), le `_peer = null` qui suit est sans effet.
  Le risque de réentrance reste dans la boucle `STATE_OPEN` de `_dispatch`, que ce
  changement ne touche pas.
- Suite : Scripts 54 (= `ls tests/test_*.gd`), 444 tests, 441 réussis, 0 échec,
  3 en attente (contenu compilé absent).

**Non bloquant.**
- `net/websocket_transport.gd:72` : la condition `opponent_id != ""` a disparu ; une
  `room_ready` sans `opponent_id` annonce désormais la perte du relais. Correct.
- `presentation/scenes/match.gd:134-140` : `_on_session_paused` / `_on_session_resumed`
  ne testent pas `_ended` (antérieur, inatteignable après `relay_lost`).
- Le banc ferme un socket en `STATE_CONNECTING` et non `STATE_OPEN` ; même branche de
  `poll()`, acceptable.
- Orphelins GUT dans le test hôte (écrans libérés par `queue_free`), motif déjà présent
  dans 024 et 029.

## Vérification IVVQ groupée (2026-12-15)

Verdict : **validé, reste `done`**. Branche `verif/backlog-2026-12-15` (depuis `master` à `c7ccf70`).

- Trou de revue comblé : socket OUVERT, appariement livré par la vraie boucle `poll()`, puis le relais raccroche (`tests/test_verification_lot_2026_12_15.gd`, hôte et invité) → `relay_lost`, « Connexion au relais perdue. », ni fenêtre de 30 s ni « L'hôte a quitté ».
- En pleine partie réseau réelle (`tests/test_verification_lot_2026_12_15_integration.gd`) : le relais tombe pendant l'exécution, les deux côtés finissent en `relay_lost`, texte affiché chez l'invité puis (autre test) chez l'hôte.
- Mutation (transport d'avant le correctif) : 3 tests de vérification et 2 d'intégration tombent (`peer_lost` / `host_disconnected`).

Suite complète : 3 passages sans contenu compilé (Scripts 57 = `ls tests/test_*.gd`, 461 tests, 458 réussis, 0 échec, 3 en attente) ; 1 passage avec contenu compilé (461/461) ; relais 11/11.
