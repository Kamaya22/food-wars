---
id: food-wars-011
title: "GameCore.tick + get_view filtré (anti-triche) + match E2E déterministe"
type: feature
status: done
priority: critical
tags: [core, gamecore, anti-cheat, integration]
project: food-wars
milestone: M2
created: 2026-07-19
updated: 2026-07-20
due: null
depends_on: [food-wars-010]
---

## Context

Plan 2, Tasks 10-11. Câblage complet du cœur et fermeture du contrat public
`start_match / apply_intent / tick / get_view`. `get_view` est le point de
filtrage anti-triche : la main de l'adversaire ne doit jamais sortir.

## Acceptance criteria

- [x] `GameCore.tick` câble timeline, events, phases
- [x] `get_view(player)` masque l'information cachée de l'adversaire
- [x] Un match complet joué de bout en bout par les tests, à seed fixe
- [x] Rejouer la même seed + les mêmes intents donne le même vainqueur
