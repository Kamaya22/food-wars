---
id: food-wars-022
title: "Écran de planning jouable — ingrédients, timeline, main de cartes"
type: feature
status: done
priority: high
tags: [presentation, planning, godot]
project: food-wars
milestone: M5
created: 2026-07-29
updated: 2026-08-02
due: null
depends_on: [food-wars-020]
---

## Context

La phase de planning est là où le joueur décide : composer le plat sous budget,
placer des actions sur la timeline, jouer des cartes. L'UI ne calcule rien —
elle lit le view-model et émet des Intentions.

## Acceptance criteria

- [x] Pose d'ingrédients avec budget restant visible
- [x] Placement d'actions sur la timeline
- [x] Main de cartes jouable (globales et contextuelles)
- [x] Chaque interaction émet une Intention ; l'état affiché vient du view-model
- [x] Intention refusée par l'hôte = retour visuel (rollback du `Reconciler`)

## Notes d'implémentation

Tâches T5 et T6 du plan 4. Commits `4f96e63` (presenters purs) et `394494e`
(écran). Suite à **213** verts, les deux cumuls annoncés par le plan.

Découpage : toute la logique est dans `PlanningPresenter` / `ViewSignature`
(`RefCounted` purs, 17 tests) ; `planning_screen.gd` n'est que du câblage — il ne
contient aucun nom de champ de vue ni littéral d'Intention.

## Vérification (IVVQ, 2026-08-02)

`tests/test_planning_screen.gd` (**17 tests**) couvre la moitié ÉCRAN des cinq
critères, que ni T5 (presenters purs) ni T6 (aucun test) ne touchaient : trajet
complet `item_activated` → Intention → `MatchSession` → cœur → vue → widgets, sur
le singleton autoload et des vues issues de `GameCore.get_view`. Suite à **230**
verts (213 + 17).

Le critère 5 n'exigeait **pas** de vérification manuelle, contrairement à ce
qu'annonçait T6 étape 4 point 8 : `GameCore._reject` →
`NetSession.events_produced` → `MatchSession.events_received` → label sont tous
synchrones. Deux tests headless l'encodent, dont le cas réaliste du double-clic
refusé sur une vue en retard (budget déjà épuisé côté hôte). Le plan a été
corrigé sur ce point.

Force des tests contrôlée par mutation de `planning_screen.gd` (motif de refus
supprimé, grisé de la main neutralisé, index de catalogue figé) : 6 échecs
attendus, aux bons endroits, puis restauration.

Reste non couvert (rendu pur, hors portée headless) : apparence du grisé,
affichage effectif des infobulles, geste de double-clic réel. Un défaut incident
hors critères a été ouvert : `food-wars-027` (le message « Action refusée » n'est
jamais effacé).
