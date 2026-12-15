---
id: food-wars-012
title: "Protocol + ITransport + InMemoryTransport"
type: feature
status: done
priority: high
tags: [net, protocol, transport]
project: food-wars
milestone: M3
created: 2026-07-23
updated: 2026-07-23
due: null
depends_on: [food-wars-011]
---

## Context

Plan 3, Tasks 1-2. Les messages de la couche réseau et l'abstraction de
transport. `InMemoryTransport` est un faux relais synchrone qui rend toute la
couche testable en headless, sans socket.

## Acceptance criteria

- [x] `net/protocol.gd` : constructeurs et lecteurs de messages
- [x] `net/i_transport.gd` : interface de transport
- [x] `InMemoryTransport` : relais synchrone déterministe pour les tests
- [x] Aucune dépendance du cœur vers `net/`
