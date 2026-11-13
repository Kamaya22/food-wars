---
id: food-wars-001
title: "Squelette de projet Godot 4.5 + GUT headless"
type: chore
status: done
priority: high
tags: [setup, gut, headless]
project: food-wars
milestone: M1
created: 2026-07-19
updated: 2026-07-19
due: null
depends_on: []
---

## Context

Plan 1, Task 1. Poser un projet Godot 4.5 exécutable en headless et une commande
GUT qui tourne, pour que tout le reste puisse être développé en TDD sans rendu.

## Acceptance criteria

- [x] `project.godot` minimal, compatible headless
- [x] GUT installé sous `addons/gut/` (non versionné, voir README)
- [x] `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit` passe
- [x] `.gitattributes` en place
