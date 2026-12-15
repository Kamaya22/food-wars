---
id: food-wars-035
title: 'Perte de la connexion locale au relais affichée comme « L''adversaire ne s''est pas reconnecté dans la fenêtre de 30 s »'
type: bug
status: backlog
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

- [ ] La fermeture du socket local après appariement produit une raison distincte de
      `peer_lost`, et un message qui parle du relais
- [ ] `room_closed` (expiration de la fenêtre de 30 s) garde son message actuel
- [ ] Test de régression qui ferme le socket local et vérifie le texte affiché
