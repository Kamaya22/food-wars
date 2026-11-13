---
id: food-wars-017
title: "Relais — reconnexion 30 s (peer_left / rejoined / room_closed)"
type: feature
status: done
priority: high
tags: [relay, reconnection]
project: food-wars
milestone: M4
created: 2026-07-23
updated: 2026-07-29
due: null
depends_on: [food-wars-016]
---

## Context

Plan 3-bis, Task 5. Une coupure réseau de l'invité ne doit pas tuer la partie :
fenêtre de reconnexion de 30 s avec pause puis resync. Le départ de l'hôte,
lui, est terminal.

## Acceptance criteria

- [x] `peer_left` (pause) → `peer_rejoined` (resync) dans la fenêtre de 30 s
- [x] `room_closed` à l'expiration de la fenêtre
- [x] `host_left` terminal
- [x] Resync de l'état par l'hôte au retour du pair
