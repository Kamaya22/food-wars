---
id: food-wars-019
title: "Harnais smoke E2E headless + checklist de test manuel"
type: chore
status: done
priority: medium
tags: [net, e2e, tooling]
project: food-wars
milestone: M4
created: 2026-07-23
updated: 2026-07-29
due: null
depends_on: [food-wars-018]
---

## Context

Plan 3-bis, Task 7. Faute de couche de présentation, une partie réelle se joue
via un harnais scripté : deux processus Godot headless jouent un match complet à
travers le vrai relais.

## Acceptance criteria

- [x] `scripts/net_smoke.gd` en modes `host` et `join <CODE>`
- [x] Temps accéléré et tick sur toutes les phases
- [x] `docs/MANUAL-E2E.md` : procédure complète, y compris scénarios de déconnexion
- [x] README documente la marche à suivre (relais + 2 clients)
