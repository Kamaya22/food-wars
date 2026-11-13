---
id: food-wars-006
title: "GameState / PlayerState sérialisables + enum Phase + Intents"
type: feature
status: done
priority: high
tags: [core, state, intents]
project: food-wars
milestone: M2
created: 2026-07-19
updated: 2026-07-19
due: null
depends_on: [food-wars-002]
---

## Context

Plan 2, Tasks 1-2. L'état de match comme donnée pure sérialisable (condition
pour l'envoyer sur le réseau plus tard), et les Intentions comme unique moyen
de le faire évoluer.

## Acceptance criteria

- [x] `PlayerState` / `GameState` sérialisables (round-trip)
- [x] Enum `Phase` : planning → exécution → jugement → fini
- [x] `Intents` : constantes de type + `validate_shape`
- [x] État de l'`Rng` transporté dans `GameState`
