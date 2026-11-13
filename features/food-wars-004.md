---
id: food-wars-004
title: "Pipeline d'authoring YAML → JSON (build_content.py)"
type: feature
status: done
priority: medium
tags: [content, tooling]
project: food-wars
milestone: M1
created: 2026-07-19
updated: 2026-07-19
due: null
depends_on: [food-wars-003]
---

## Context

Plan 1, Task 6. Authoring à la main en YAML sous `content/source/`, compilé en
JSON sous `content/compiled/` (gitignoré). Le runtime ne lit que du JSON.

## Acceptance criteria

- [x] `scripts/build_content.py` (Python 3 + PyYAML, build-time uniquement)
- [x] Contenu seed éditable sous `content/source/*.yaml`
- [x] Chargement JSON depuis fichier côté runtime
- [x] `test_content_compiled.gd` valide les YAML réels ; reste *pending* si non compilé
