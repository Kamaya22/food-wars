---
id: food-wars-013
title: "Reconciler — view-model client + rollback optimiste"
type: feature
status: done
priority: high
tags: [net, client, reconciliation]
project: food-wars
milestone: M3
created: 2026-07-23
updated: 2026-07-23
due: null
depends_on: [food-wars-012]
---

## Context

Plan 3, Task 3. Magasin de view-model côté client : applique les snapshots
filtrés reçus de l'hôte, autorise une prédiction optimiste locale et la
réconcilie (rollback) quand le snapshot autoritaire arrive.

## Acceptance criteria

- [x] `net/reconciler.gd` : magasin de view-model client
- [x] Prédiction optimiste des intentions locales
- [x] Rollback sur snapshot autoritaire divergent
- [x] Le client ne décide de rien : l'hôte reste seul juge
