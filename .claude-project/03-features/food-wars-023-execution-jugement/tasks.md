# food-wars-023 — Écran d'exécution + révélation du jugement

Source : `docs/superpowers/plans/2026-08-02-food-wars-plan4-couche-presentation.md`,
tâches **T7 et T8**.

Point de départ : **230 tests** verts (fin de `food-wars-022`).
Résultat : **251** verts (T7 +21, T8 +0).

## Critères d'acceptation du ticket → tâches du plan

| Critère | Couvert par |
|---|---|
| Progression de la timeline visible pendant l'exécution | T7 (`timeline_progress`) → T8 (`✔` / `▶` / `…`) |
| Événements aléatoires annoncés à l'écran | T7 (`event_lines`) → T8 (journal alimenté par `events_received`) |
| Les deux plats révélés en phase de jugement | T7 (`dish_comparison`) → T8 (liste « Les deux plats ») |
| Détail du score par critère + vainqueur | T7 (`score_breakdown`, `outcome_text`, `verdict_lines`) → T8 |
| Retour au menu / rejouer depuis l'écran de fin | T8 (bouton « Retour au menu » de `judgment_screen.gd`) |

## T7 — Presenters exécution / jugement + test d'équivalence

- [x] Écrire `tests/test_card_playability_equivalence.gd` (7 cas du plan)
- [x] **Ajouter les deux cas qui attrapent la divergence connue** — cf. ci-dessous
- [x] Corriger `_target_of` (le cœur fait foi)
- [x] Écrire `tests/test_execution_presenter.gd` (4 tests), échec vérifié
- [x] Écrire `tests/test_judgment_presenter.gd` (8 tests), échec vérifié
- [x] Implémenter `execution_presenter.gd` et `judgment_presenter.gd`
- [x] Suite complète : **251** verts
- [x] Commit `ba878a1`

## T8 — Écrans d'exécution et de jugement

- [x] Écrire `presentation/scenes/execution_screen.gd`
- [x] Écrire `presentation/scenes/judgment_screen.gd`
- [x] Aiguiller les quatre phases dans `match.gd::_screen_for`
- [x] Suite complète : **251** verts (+0)
- [ ] **Vérification manuelle non exécutée : demande un affichage.** 9 points, dont
      4 qui sont le seul contrôle de quatre critères. Cf. plan T8 étape 5.
- [x] Commit `5bdec38`

## Notes d'exécution

### La divergence de désignation de cible est tombée, dans les deux sens

Relevée en revue de `food-wars-022`, elle est maintenant sous garde et corrigée :

- `CardResolver.target_id` → premier de `state.player_order` qui n'est pas le lanceur ;
- `PlanningPresenter._target_of` → **triait** les adversaires par ordre alphabétique.

Les sept cas du plan ne pouvaient pas la voir : à deux joueurs, il n'y a qu'un seul
adversaire, donc tout choix le désigne. Deux cas à **trois** joueurs l'ont exposée —
un faux négatif (carte annoncée injouable alors qu'elle l'est) et son symétrique, un
faux positif. Sans le second, un presenter qui viserait toujours le *dernier* de
l'alphabet aurait passé.

Correction côté presenter, jamais côté cœur : `opponents.keys()[0]` sans tri.
`get_view` construit `opponents` en parcourant `player_order`, et les dictionnaires
Godot conservent leur ordre d'insertion. La convention est maintenant explicite en
tête de `judgment_presenter.gd` et appliquée à `opponent_rows` et `_opponent_dish`.
Les critères, eux, restent triés : c'est du contenu, sans ordre de table.

### Le garde de totaux a refusé mon raccourci

En ajoutant deux tests, j'ai mis à jour le récapitulatif du plan (T7 +19 → +21,
cumuls 251). La suite est tombée en échec : le garde ne se contente pas de vérifier
que le plan est cohérent avec lui-même, il **compte les `func test_` réellement
écrits dans le bloc de code de la tâche** et les compare au récapitulatif. Il a donc
fallu porter les deux tests dans le plan, pas seulement leur nombre. C'est le
comportement voulu — et la troisième fois que ce garde attrape quelque chose.

Corrigé au passage : trois étapes du plan annonçaient encore « 232 tests », chiffre
d'avant le réalignement fait en vérification de 022.

### Sonde d'exécution des écrans (jetable, non versionnée)

La vérification manuelle m'étant inaccessible, j'ai instancié les deux écrans sous
GUT et vérifié l'aiguillage des quatre phases, puis supprimé la sonde. Constaté :

- timeline `✔ Cuire` / `▶ Mixer` / `… Assaisonner` ;
- ligne adverse `p1 — [Cuire] → Mixer | main : 2 | plat : …` — le nombre de cartes,
  jamais leur identité ;
- `Sabotage` **dé-grisée** en exécution quand l'action liée tourne chez la cible ;
- journal : `⚡ Coupure de courant`, et la carte jouée n'y figure pas ;
- jugement : `VICTOIRE`, « Vous : 13.5 », six lignes de plats distinctes, détail
  `gras (×0.5) — 1.5` + `umami (×1.5) — 12.0` = **13.5**, exactement le score du cœur ;
- aiguillage : PLANNING → planning, EXECUTION → execution, JUDGMENT **et** FINISHED
  → judgment.

**Couplage non testé repéré au passage** : `JudgmentScreen.refresh` lit
`MatchSession.local_id()`. Ma première sonde n'avait pas ouvert de session — l'écran
a alors annoncé `DÉFAITE` au vainqueur, sans rien signaler. Ce n'est **pas** un
défaut atteignable en jeu (`view()` rend `{}` sans session, et `match.gd` ignore les
vues vides, donc un `local_id` vide implique un écran non rafraîchi), mais c'est un
couplage qu'aucun test ne couvre — les tests de presenter passent le `local_id` en
paramètre. À encoder côté écran.

### Reste non couvert

Rendu pur : apparence des marqueurs, infobulles, double-clic réel, et le
comportement du bouton « Retour au menu » (`change_scene_to_file`), qu'aucune sonde
headless ne peut exercer utilement.
