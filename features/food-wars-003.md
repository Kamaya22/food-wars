---
id: food-wars-003
title: "Contenu typé : Resources + ContentDB + ContentLoader validant"
type: feature
status: done
priority: high
tags: [content, validation]
project: food-wars
milestone: M1
created: 2026-07-19
updated: 2026-07-19
due: null
depends_on: [food-wars-001]
---

## Context

Plan 1, Tasks 4-5. Charger ingrédients / actions / cartes / événements /
critères / config en Resources typées, avec validation stricte : le contenu
invalide est refusé au chargement, jamais toléré.

## Acceptance criteria

- [x] Resources typées avec `from_dict` (ingredient, action, card, event, criterion, match_config)
- [x] `ContentDB` : registres en lecture seule
- [x] `ContentLoader` : parse, valide, résout les références
- [x] `load_from_dict` pour des tests sans fichier
- [x] Garde anti-crash sur entrées non-dict
