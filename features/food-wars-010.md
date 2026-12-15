---
id: food-wars-010
title: "Dish + PhaseMachine (transitions et jugement de fin)"
type: feature
status: done
priority: high
tags: [core, phases, judgment]
project: food-wars
milestone: M2
created: 2026-07-19
updated: 2026-07-19
due: null
depends_on: [food-wars-005, food-wars-009]
---

## Context

Plan 2, Task 9. Le plat final construit depuis l'état, et la machine à phases
qui pilote planning → exécution → jugement → fini puis appelle le
`JudgmentEngine`.

## Acceptance criteria

- [x] `Dish` : plat final dérivé de l'état de joueur
- [x] `PhaseMachine` : transitions conformes au design
- [x] Jugement déclenché à l'entrée en phase de jugement
- [x] Match terminé = état `fini` stable
