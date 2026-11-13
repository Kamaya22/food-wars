---
id: food-wars-005
title: "StatEngine + JudgmentEngine — calcul de plat et vainqueur"
type: feature
status: done
priority: high
tags: [core, judgment]
project: food-wars
milestone: M1
created: 2026-07-19
updated: 2026-07-19
due: null
depends_on: [food-wars-002, food-wars-003]
---

## Context

Plan 1, Tasks 7-9. Du contenu chargé jusqu'au vainqueur : appliquer les effets
des ingrédients et actions pour obtenir les stats d'un plat, puis départager
deux assiettes sur des critères pondérés versionnés.

## Acceptance criteria

- [x] `StatEngine` : application d'effets + calcul du plat
- [x] `JudgmentEngine` : score pondéré par critères + désignation du vainqueur
- [x] Test d'intégration contenu → calcul → jugement de bout en bout
