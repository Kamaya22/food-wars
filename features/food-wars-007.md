---
id: food-wars-007
title: "GameCore.start_match + apply_intent (planning sous budget)"
type: feature
status: done
priority: high
tags: [core, gamecore, planning]
project: food-wars
milestone: M2
created: 2026-07-19
updated: 2026-07-19
due: null
depends_on: [food-wars-006]
---

## Context

Plan 2, Tasks 3-4. La façade publique du cœur démarre un match depuis le
contenu et accepte les intentions de planning (pose d'ingrédients et d'actions
sous contrainte de budget), en mutant l'état et en retournant un flux d'events.

## Acceptance criteria

- [x] Fixture de contenu de match partagée pour les tests
- [x] `GameCore.start_match` déterministe à seed donnée
- [x] `apply_intent` : intentions de planning validées et bornées par le budget
- [x] Intentions invalides refusées sans corrompre l'état
