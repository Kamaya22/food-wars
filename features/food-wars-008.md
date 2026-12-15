---
id: food-wars-008
title: "EffectResolver + CardResolver (cartes globales et contextuelles)"
type: feature
status: done
priority: high
tags: [core, cards, effects]
project: food-wars
milestone: M2
created: 2026-07-19
updated: 2026-07-19
due: null
depends_on: [food-wars-007]
---

## Context

Plan 2, Tasks 5-6. Résolution des effets sur les stats (dont la règle
`delay_execution_seconds`) et de l'intention `PLAY_CARD` : deck, pioche, cartes
globales vs contextuelles.

## Acceptance criteria

- [x] `EffectResolver` : effets sur stats + règle `delay_execution_seconds`
- [x] `CardResolver` : intention `play_card`, cartes globales et contextuelles
- [x] Deck et pioche déterministes via l'`Rng` seedé
