---
id: food-wars-015
title: "Sérialisation JSON du protocol + poll / suspend / resume"
type: feature
status: done
priority: high
tags: [net, protocol, transport]
project: food-wars
milestone: M4
created: 2026-07-23
updated: 2026-07-23
due: null
depends_on: [food-wars-014]
---

## Context

Plan 3-bis, Tasks 1-3. Préparer la couche moteur au transport réel : messages
sérialisables en JSON, transport sondé par `poll()`, et distinction entre
suspension transitoire et déconnexion définitive.

## Acceptance criteria

- [x] `Protocol.serialize` / `deserialize` (JSON), round-trip testé
- [x] `ITransport.poll()` + signaux `peer_suspended` / `peer_resumed`
- [x] `NetSession` : `host_resync`, `session_resumed`
- [x] `peer_disconnected` est **terminal** côté Godot
