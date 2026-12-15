# food-wars-022 — Écran de planning jouable

Source : `docs/superpowers/plans/2026-08-02-food-wars-plan4-couche-presentation.md`,
tâches **T5 et T6**.

Point de départ : **196 tests** verts (fin de `food-wars-021`).
Cumuls annoncés par le plan : T5 → **213**, T6 → **213** (T6 est du câblage pur,
sa logique est couverte par T5).

## Critères d'acceptation du ticket → tâches du plan

| Critère | Couvert par |
|---|---|
| Pose d'ingrédients avec budget restant visible | T5 (`budget_text`, `ingredient_catalog`, `chosen_ingredients`) → T6 (colonnes + label) |
| Placement d'actions sur la timeline | T5 (`action_catalog`, `timeline_rows`) → T6 |
| Main de cartes jouable (globales et contextuelles) | T5 (`hand_rows`, `card_playable`) → T6 (items grisés + infobulle du motif) |
| Chaque interaction émet une Intention ; l'état affiché vient du view-model | T5 (constructeurs d'Intentions) → T6 (`MatchSession.submit`, `refresh(view)` seule source d'affichage) |
| Intention refusée par l'hôte = retour visuel | T6 (label piloté par `events_received` / `intent_rejected`) — **vérification manuelle uniquement**, cf. T6 étape 4 point 8 |

## T5 — `ViewSignature` + `PlanningPresenter` (logique pure)

- [x] Écrire `tests/test_view_signature.gd` (6 tests) et vérifier l'échec
- [x] Écrire `presentation/view_models/view_signature.gd`
- [x] `godot --headless --import` puis test ciblé vert (202)
- [x] Écrire `tests/test_planning_presenter.gd` (11 tests) et vérifier l'échec
- [x] Écrire `presentation/view_models/planning_presenter.gd`
- [x] Test ciblé vert
- [x] Suite complète : **213** verts — conforme au cumul annoncé
- [x] Commit `4f96e63`

## T6 — `planning_screen.gd` : l'écran jouable

- [x] Écrire `presentation/scenes/planning_screen.gd`
- [x] Brancher `_screen_for` dans `presentation/scenes/match.gd`
- [x] `godot --headless --import` puis suite complète : **213** verts (aucun test nouveau)
- [ ] **Vérification manuelle (`godot` sans `--headless`) — non exécutée : demande un
      affichage.** 8 points, dont le seul contrôle du critère « Intention refusée =
      retour visuel ». Cf. plan T6 étape 4.
- [x] Commit `394494e`

## Notes d'exécution

### Contraintes d'architecture revérifiées après T6

- `grep -rln "GameCore\|NetSession\|Protocol\.\|Reconciler\|Transport" presentation/`
  → `presentation/match_session.gd` seul. La frontière moteur/transport tient.
- `grep -rn "extends Node\|get_tree\|\.tscn" core/` → muet. `core/` intouché.

### Sonde d'exécution de l'écran (jetable, non versionnée)

La vérification manuelle m'étant inaccessible, j'ai instancié `PlanningScreen` sous
GUT headless et l'ai nourri de vues réelles, puis supprimé la sonde. Constaté :

- budget « Budget restant : 10 », catalogue à 4 entrées triées par id, 3 actions,
  main à 2 entrées, bouton « Je suis prêt » ;
- après pose d'une tomate : budget 8, panier 1, plat `umami 3  acide 4` — la ligne
  Plat suit bien, c'est ce que `dish` dans `ViewSignature` garantit ;
- `_on_events_received([{intent_rejected, reason}])` → « Action refusée : budget
  insuffisant ».

Cela couvre l'instanciation et le rafraîchissement, **pas** le rendu (placement,
grisé effectif, infobulles, double-clic). Les 8 points manuels restent dus.

### Écarts avec le plan

Aucun. Les deux cumuls annoncés (213 après T5, 213 après T6) sont tombés juste.

### Report du lobby (`food-wars-021`)

Le `VBoxContainer` du lobby reçoit `PRESET_CENTER` alors que sa taille est encore
nulle — signalé en revue de 021, à confirmer lors de la même session d'affichage.
`planning_screen.gd` n'a pas le problème : sa racine est en `PRESET_FULL_RECT`.
