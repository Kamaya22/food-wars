---
id: food-wars-018
title: "WebSocketTransport Godot (socket + handshake relais + dispatch)"
type: feature
status: done
priority: critical
tags: [net, transport, websocket]
project: food-wars
milestone: M4
created: 2026-07-23
updated: 2026-07-29
due: null
depends_on: [food-wars-016]
---

## Context

Plan 3-bis, Task 6. L'implémentation réelle de `ITransport` : `WebSocketPeer`,
handshake de room avec le relais, puis dispatch des messages de jeu vers
`NetSession` — le tout interchangeable avec `InMemoryTransport`.

## Acceptance criteria

- [x] `net/websocket_transport.gd` implémente `ITransport`
- [x] Handshake host (`create`) et guest (`join{code}`)
- [x] Dispatch des messages de contrôle vs messages de jeu
- [x] Mapping vers `peer_suspended` / `peer_resumed` / `peer_disconnected`
