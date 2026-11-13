---
type: roadmap
aliases: [Roadmap]
tags: [food-wars/roadmap]
related:
  - "[[docs/Accueil]]"
---
# Food Wars — Roadmap

Duel culinaire 1v1 en ligne sur Godot 4.5 / GDScript. Quatre couches, dépendances
strictement descendantes : contenu → cœur → réseau → présentation. Le principe non
négociable : *la logique de jeu ne connaît ni le rendu, ni le réseau.*

Les jalons M1 à M4 sont livrés et couverts par 129 tests Godot + 9 tests Node.
M5 n'a pas encore de spec : c'est là que le travail reprend.

## M1 — Fondations & contenu *(livré)*
- Squelette de projet Godot 4.5 + GUT headless [[food-wars-001]]
- Stats figées + Rng seedé déterministe [[food-wars-002]]
- Contenu typé : Resources + ContentDB + ContentLoader validant [[food-wars-003]]
- Pipeline d'authoring YAML → JSON [[food-wars-004]]
- StatEngine + JudgmentEngine [[food-wars-005]]

## M2 — Cœur de partie & machine à phases *(livré)*
- GameState / PlayerState + enum Phase + Intents [[food-wars-006]]
- GameCore.start_match + apply_intent (planning) [[food-wars-007]]
- EffectResolver + CardResolver [[food-wars-008]]
- Timeline + EventScheduler [[food-wars-009]]
- Dish + PhaseMachine [[food-wars-010]]
- GameCore.tick + get_view filtré + match E2E déterministe [[food-wars-011]]

## M3 — Réseau, couche moteur *(livré)*
- Protocol + ITransport + InMemoryTransport [[food-wars-012]]
- Reconciler client [[food-wars-013]]
- NetSession hôte / invité + intégration réseau [[food-wars-014]]

## M4 — Transport réel : relais + WebSocket *(livré)*
- Sérialisation JSON + poll / suspend / resume [[food-wars-015]]
- Relais WebSocket Node — rooms par code [[food-wars-016]]
- Relais — reconnexion 30 s [[food-wars-017]]
- WebSocketTransport Godot [[food-wars-018]]
- Harnais smoke E2E + checklist manuelle [[food-wars-019]]

## M5 — Couche de présentation *(à faire)*
Le dépôt ne contient aucune scène : le jeu ne se joue à la main nulle part.
- Design + plan de la couche présentation [[food-wars-020]]
- Scènes de lobby (créer / rejoindre par code) [[food-wars-021]]
- Écran de planning jouable [[food-wars-022]]
- Écran d'exécution + révélation du jugement [[food-wars-023]]
- Partie complète jouable à la main [[food-wars-024]]
