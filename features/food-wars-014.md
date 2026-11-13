---
id: food-wars-014
title: "NetSession hôte autoritaire / invité + match E2E à travers la couture réseau"
type: feature
status: done
priority: critical
tags: [net, session, integration]
project: food-wars
milestone: M3
created: 2026-07-23
updated: 2026-07-23
due: null
depends_on: [food-wars-013]
---

## Context

Plan 3, Tasks 4-5. La session réseau : l'hôte détient le `GameCore` et diffuse
des snapshots filtrés par `get_view` ; l'invité envoie des intentions et
applique ce qu'il reçoit.

## Acceptance criteria

- [x] `net/net_session.gd` : rôles hôte et invité
- [x] Diffusion de snapshots filtrés (jamais la main de l'adversaire)
- [x] Intentions de l'invité routées vers l'hôte
- [x] Test d'intégration : match déterministe complet à travers la couture réseau
