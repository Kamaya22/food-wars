---
id: food-wars-009
title: "Timeline séquentielle + EventScheduler seedé"
type: feature
status: done
priority: high
tags: [core, timeline, events]
project: food-wars
milestone: M2
created: 2026-07-19
updated: 2026-07-19
due: null
depends_on: [food-wars-008]
---

## Context

Plan 2, Tasks 7-8. Exécution des actions dans le temps, action après action, et
événements aléatoires tirés dans des fenêtres temporelles — sans jamais casser
le déterminisme.

## Acceptance criteria

- [x] `Timeline` : progression séquentielle + pioche sur transition
- [x] `EventScheduler` : événements windowés, tirés via l'`Rng` seedé
- [x] Garde anti-hang + validation `event_frequency_window_sec > 0`
- [x] Alignement de la règle de coupure d'événement (`delay_execution_seconds`)
