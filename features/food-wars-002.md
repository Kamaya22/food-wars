---
id: food-wars-002
title: "Stats figées + Rng seedé déterministe"
type: feature
status: done
priority: high
tags: [core, determinism]
project: food-wars
milestone: M1
created: 2026-07-19
updated: 2026-07-19
due: null
depends_on: [food-wars-001]
---

## Context

Plan 1, Tasks 2-3. Les deux invariants du cœur : les six clés de stats
(`umami, sucre, acide, gras, amer, texture`) définies une seule fois, et tout
l'aléa passant par une instance `Rng` seedée et injectée — jamais `randi()`.

## Acceptance criteria

- [x] `core/stats.gd` : clés figées dans cet ordre + helpers purs (empty/add/clamp)
- [x] `core/rng.gd` : générateur seedé, état sérialisable
- [x] Même seed + mêmes entrées = même résultat
- [x] Aucun appel à l'aléa global dans `core/`
