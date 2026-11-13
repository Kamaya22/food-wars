---
id: food-wars-016
title: "Relais WebSocket Node — rooms par code, routage opaque"
type: feature
status: done
priority: high
tags: [relay, node, websocket]
project: food-wars
milestone: M4
created: 2026-07-23
updated: 2026-07-29
due: null
depends_on: [food-wars-015]
---

## Context

Plan 3-bis, Task 4. Un relais Node/ws qui **ne connaît aucune règle du jeu** :
il apparie deux sockets dans une room, attribue les rôles `host` / `guest`,
génère la seed partagée, et transfère les messages de jeu verbatim.

## Acceptance criteria

- [x] `create` → `created{code}` ; `join{code}` → `room_ready{role,seed,opponent_id}`
- [x] `error{reason}` sur code inconnu ou room pleine
- [x] Tout message portant `kind` transféré verbatim au pair
- [x] Suite de tests `node --test relay/relay.test.js`
