---
type: spec
date: 2026-08-02
milestone: [M5]
aliases: [Spec présentation]
tags: [food-wars/spec]
plans:
  - "[[2026-08-02-food-wars-plan4-couche-presentation]]"
related:
  - "[[2026-07-19-food-wars-architecture-design]]"
---
# Food Wars — Plan 4 : Couche de présentation — Design

**Date** : 2026-08-02
**Statut** : validé, prêt pour writing-plans
**Portée** : rendre le jeu **jouable à la main**. Le cœur, le réseau et le transport réel
sont livrés et testés (129 tests Godot, 9 tests Node), mais le dépôt ne contient
**aucune scène** : `run/main_scene` est vide. Ce design pose la frontière
présentation ↔ réseau ↔ cœur, l'arbre de scènes, et le découpage des tickets
`food-wars-021` à `food-wars-024`.

Ce design prolonge la §6 de `2026-07-19-food-wars-architecture-design.md`
(arborescence `presentation/` : `scenes/`, `ui/`, `view_models/`, `input/`) et
consomme les couches livrées par
`2026-07-23-food-wars-networking-design.md` et
`2026-07-23-food-wars-networking-realtransport-design.md`.

## Décisions verrouillées (brainstorming)

- **Ambition visuelle** : **grey-box fonctionnel**. Uniquement des `Control`
  natifs (`Button`, `VBoxContainer`, `ItemList`, `Label`). Zéro asset, zéro
  `Theme`, zéro animation. La direction artistique reste hors périmètre
  (architecture §9).
- **Propriété de la session** : un **autoload `MatchSession` (`Node`)** détient
  `ContentDB`, le transport et la `NetSession`, et porte la seule boucle de frame
  du projet. Il survit au changement de scène lobby → match.
- **Mode local** : `MatchSession.start_local()` monte la boucle hôte + invité
  factice sur `InMemoryTransport.pair()`. Une seule instance Godot, aucun relais,
  et le chemin de code exercé reste celui du vrai réseau — indispensable pour
  itérer sur les écrans.
- **Tests** : toute la logique vit dans des **presenters `RefCounted` purs**
  couverts par GUT headless ; les écrans ne gardent que du câblage, lui-même
  couvert headless (§9). Ne reste manuel que le rendu et le chemin relais réel.

---

## 1. La frontière, et comment elle est vérifiée

Le principe non négociable de l'architecture — *la logique de jeu ne connaît ni le
rendu, ni le réseau* — se traduit ici en trois règles mécaniquement vérifiables :

1. **`core/` n'est pas modifié.** Aucun `Node`, aucun `get_tree()`, aucun
   `preload` de scène n'y apparaît. Le plan en fait un critère : un `grep` sur
   `core/` doit rester muet sur `extends Node`, `get_tree`, `.tscn`.
2. **Aucun écran ne touche le moteur ni le transport** — `GameCore`, une instance
   de `GameState`, `NetSession`, `Protocol`, `Reconciler`, un transport. Les
   écrans et les presenters ne parlent qu'à `MatchSession` et à un `ContentDB` en
   lecture seule. `presentation/match_session.gd` est le **seul** fichier de
   `presentation/` autorisé à connaître ces types — c'est sa raison d'être :
   quelqu'un doit appeler `GameCore.start_match()` avec la seed du relais, comme
   le fait `scripts/net_smoke.gd`. Toute la frontière tient donc dans un fichier,
   et le plan en fait un critère : `grep -rln "GameCore\|NetSession\|Protocol\.\|Reconciler\|Transport" presentation/`
   ne doit remonter que `match_session.gd`.

   Le **vocabulaire pur** reste en revanche partagé : `Intents.*`, `Stats.KEYS`,
   l'énumération `GameState.Phase`, `ContentDB` et les Resources sont utilisables
   partout dans `presentation/`. Ce sont des constantes et des types de données
   sans comportement — `view["phase"]` transporte déjà un `int` de
   `GameState.Phase`. Les recopier dans la présentation pour « respecter » la
   frontière ne ferait que créer une source de dérive.
3. **Un seul canal dans chaque sens.**

```
MatchSession.view()  ──►  presenter (pur)  ──►  Control natifs
Control natifs  ──►  presenter (pur)  ──►  MatchSession.submit(intent)
```

Les écrans **ne savent pas** s'ils tournent chez l'hôte ou chez l'invité. C'est
toute la raison d'être de la façade : `MatchSession` absorbe l'asymétrie
`host_view()` / `reconciler.current_view()` et `host_apply_local()` /
`send_intent()`.

---

## 2. `MatchSession` — autoload `Node`

Enregistré comme autoload dans `project.godot`. Fichier :
`presentation/match_session.gd`.

### API consommée par les scènes

| Membre | Rôle |
|---|---|
| `start_local(time_scale := 1.0, seed_value := -1)` | Session hôte sur `InMemoryTransport` + adversaire factice ; `seed_value < 0` tire au sort |
| `create_room(url)` | `WebSocketTransport.connect_create(url)` ; le code arrive par `room_created` |
| `join_room(code, url := DEFAULT_RELAY_URL)` | `WebSocketTransport.connect_join(url, code)` — le code est saisi à chaque partie, l'URL a un défaut |
| `view() -> Dictionary` | `host_view()` si hôte, `reconciler.current_view()` si invité |
| `submit(intent) -> void` | `host_apply_local(intent)` si hôte, `send_intent(intent)` si invité |
| `db() -> ContentDB` | Le contenu chargé au boot |
| `local_id() -> String` | Identité du joueur local (absente de la vue — voir §7) |
| `leave()` | Détruit session et transport, retour à l'état neutre |
| `is_host() -> bool` | Rôle du joueur local ; les écrans n'en ont pas besoin, `submit()` absorbant l'asymétrie |
| `boot(db)` | Injection de contenu, réservée aux tests ; en jeu `_ready()` charge le contenu compilé |
| `default_relay_url() -> String` | Valeur de départ du champ « Relais » du lobby |

### Signaux

`room_created(code)` · `match_started(is_host: bool)` · `view_updated(view)` ·
`events_received(events)` · `session_paused(peer)` · `session_resumed(peer)` ·
`session_ended(reason)`

Les quatre derniers sont des relais des signaux `NetSession` / `WebSocketTransport`
déjà livrés — `MatchSession` n'invente aucune sémantique de panne.

### La boucle de frame

```gdscript
func _process(delta: float) -> void:
    if _transport == null:
        return
    var d: float = delta * _time_scale
    # Le transport est sondé AVANT toute session, et non à travers elle : en mode
    # relais c'est lui qui livre `room_ready`, et tant qu'il n'a pas été sondé
    # `_session` reste nul. Poller via la session ne démarrerait jamais la partie.
    _transport.poll(d)
    if _session == null:
        return
    if _is_host and _session.host_state().phase != GameState.Phase.FINISHED:
        _session.host_tick(d)         # planning 150 s, exécution 330 s, jugement 60 s
    view_updated.emit(view())
```

C'est le **seul** endroit du projet qui tient une boucle de frame. `net_smoke.gd`
accélérait le temps (1 s de jeu par frame) parce qu'il était un harnais ; ici on
tourne au delta réel, une partie dure ~9 minutes in-game.

### Pourquoi `view_updated` part à chaque frame

`phase_time_left` change en continu : aucun test d'égalité ne peut filtrer les
émissions. Reconstruire les `ItemList` 60 fois par seconde ferait clignoter
l'écran et perdrait la sélection en cours. La réponse est un helper **pur** :

```gdscript
ViewSignature.of(view) -> String   # ignore phase_time_left ; couvre phase, budget,
                                   # ingrédients, timeline, main, ready, exec_index,
                                   # dish, result — et côté adverse dish et hand_count
```

Chaque écran garde la dernière signature et ne redessine ses listes que si elle a
changé ; le label de minuteur, lui, se met à jour à chaque frame. La logique est
pure, donc testée sous GUT.

### Le mode local en détail

`start_local()` monte la **boucle complète hôte + invité en mémoire**, exactement
le montage de `tests/test_integration_net_match.gd` :

```gdscript
var p := InMemoryTransport.pair("local", "dummy")
var state := GameCore.start_match(_db, _db.match_config, seed, ["local", "dummy"])
_session = NetSession.create_host(_db, state, p[0], "local", ["dummy"])
_dummy   = NetSession.create_guest(_db, p[1], "dummy", "local")
_dummy.send_intent({"type": Intents.SET_READY, "ready": true})
```

L'adversaire factice se déclare prêt et ne fait plus rien : dès que le joueur
local se déclare prêt à son tour, `maybe_end_planning` bascule en exécution — on
n'attend pas les 150 s du minuteur de planning. Le chemin de code exercé est
**celui du vrai réseau** : mêmes `NetSession`, même `Protocol`, même `Reconciler`,
seul le transport change.

L'exécution dure malgré tout 330 s et le jugement 60 s en temps de jeu. Pour ne
pas attendre 6,5 minutes à chaque essai d'écran, `start_local(time_scale := 1.0)`
applique un multiplicateur au delta passé à `host_tick`. Il est **réservé au mode
local** : `create_room` / `join_room` tournent toujours au delta réel.

---

## 3. Deux ajouts à `net/`, strictement additifs

### 3.1 `NetSession.events_produced` — l'hôte ne voit pas ses propres événements

Aujourd'hui `host_apply_local()` et `host_tick()` font `_broadcast(res.events)`
puis **jettent** `res.events`. L'hôte ne peut donc rien afficher : ni `judged`,
ni `match_finished`, ni `card_played`, ni `intent_rejected`. C'est bloquant pour
l'écran de jugement (`food-wars-023`).

Ajout : `signal events_produced(events: Array)`, émis

- dans `_broadcast(events)` côté hôte (avant l'envoi aux pairs),
- à la réception d'un message `KIND_EVENTS` côté invité.

Les deux rôles reçoivent donc le même flux, ce qui rend les écrans symétriques.
`last_events` reste en place : les tests existants ne bougent pas.

### 3.2 Rien d'autre

`core/`, `Protocol`, `Reconciler`, `ITransport`, `WebSocketTransport` et le relais
sont consommés tels quels.

---

## 4. Chargement du contenu en production

`MatchContent.db()` est une **fixture de test** (`tests/fixtures/match_content.gd`)
qui construit un `ContentDB` depuis `ValidContent.make()`. Il n'existe aucun
chemin de chargement du contenu réel ; `scripts/net_smoke.gd` utilise lui aussi la
fixture.

Ajout : `content/game_content.gd` →

```gdscript
class_name GameContent
static func load_db() -> ContentDB   # res://content/compiled/content.json via ContentLoader
```

Échec bruyant (`push_error` + message explicite) si le fichier manque — c'est le
signe qu'il faut lancer `python scripts/build_content.py`. `MatchSession` l'appelle
une fois au boot. Les tests gardent leur fixture ; `net_smoke.gd` reste inchangé
(hors périmètre).

---

## 5. Arbre de scènes

```
presentation/
├─ match_session.gd                 # autoload (Node) — seule boucle de frame du projet
├─ scenes/
│  ├─ lobby.tscn  · lobby.gd        # Local · Créer (affiche le code) · Rejoindre <code>
│  ├─ match.tscn  · match.gd        # coquille : minuteur, bandeau d'état, aiguillage par phase
│  ├─ planning_screen.gd            # Control, instancié par la coquille
│  ├─ execution_screen.gd
│  └─ judgment_screen.gd
└─ view_models/                     # RefCounted purs, aucun Node, testés sous GUT
   ├─ view_signature.gd
   ├─ planning_presenter.gd
   ├─ execution_presenter.gd
   └─ judgment_presenter.gd
```

`run/main_scene` = `res://presentation/scenes/lobby.tscn`.

**Un seul `change_scene_to_file` dans tout le jeu** : lobby → match, sur
`match_started`. Ensuite `match.gd` échange ses sous-écrans selon `view["phase"]`
— pas de rechargement de scène, minuteur et bandeau restent en place. La
transition `FINISHED` affiche un retour au lobby (`leave()` puis changement de
scène).

**Seuls deux `.tscn` existent**, et ils ne contiennent qu'un nœud racine portant
son script : `lobby.tscn` (cible de `run/main_scene`) et `match.tscn` (cible de
l'unique `change_scene_to_file`). Les trois écrans de phase sont des `Control`
construits **en GDScript** et instanciés par la coquille. En grey-box, une
hiérarchie de `Control` écrite en code est plus lisible, plus diffable et plus
sûre à modifier qu'un `.tscn` édité à la main ; et il n'y a ni asset ni mise en
page fine à placer visuellement.

L'architecture §6 prévoyait aussi `ui/` et `input/`. En grey-box ces deux dossiers
n'ont rien à contenir : les `Control` natifs *sont* l'UI, et la saisie se limite à
des signaux `pressed`. On ne les crée pas — YAGNI.

---

## 6. Les presenters portent toute la logique

Fonctions **statiques pures** : `(view, db) → lignes affichables` et
`(saisie) → dict d'Intention`. Les `.gd` de scène ne contiennent **aucun littéral
de règle** : ni nom de champ de la vue, ni chaîne de type d'intent.

### `PlanningPresenter`

| Fonction | Sortie |
|---|---|
| `ingredient_catalog(db, view)` | `[{id, name, cost, affordable}]` — `affordable` = `cost <= you.budget_left` et `you.ingredients.size() < db.match_config.ingredients_per_player_max` |
| `chosen_ingredients(db, view)` | `[{index, id, name, cost}]` |
| `action_catalog(db, view)` | `[{id, name, addable}]` |
| `timeline_rows(db, view)` | `[{index, id, name}]` |
| `hand_rows(db, view)` | `[{card_id, name, playable, reason}]` — voir §7 |
| `budget_text(view)` | `"Budget restant : 4"` — la vue porte `you.budget_left`, pas le budget initial |
| `dish_rows(view)` | Les stats du plat courant (`you.dish`) |
| `ready_button_text(view)` | `"Je suis prêt"` / `"Annuler prêt"` selon `you.ready` |
| `add_ingredient(id)` … `toggle_ready(view)` | Constructeurs de dicts d'Intention |

Les bornes (`ingredients_per_player_max`, `timeline_actions_max`, budget) ne sont **pas** dans la vue
— `get_view` ne renvoie que `phase`, `phase_time_left`, `result`, `you`,
`opponents`. Le presenter les lit dans `db.match_config`, que le client a déjà
chargé : aucune modification de `core/` n'est nécessaire.

Il n'y a **pas** de `can_ready()` : le cœur n'impose aucun minimum d'ingrédients
ou d'actions pour se déclarer prêt (`GameCore` accepte `SET_READY` sans condition).
La présentation n'a pas à inventer une règle que le cœur n'applique pas ; le bouton
bascule simplement l'état.

### `ExecutionPresenter`

`timeline_progress(db, view)` → `[{index, name, state}]` avec `state` ∈
`done` / `current` / `pending`, dérivé de `you.exec_index`.
`opponent_rows(db, view)` n'expose que ce que la vue publique autorise : ingrédients,
timeline, `ready`, `exec_index`, `dish`, `hand_count`, `deck_count` — **jamais** la
main adverse. L'anti-triche reste porté par `get_view`, la présentation n'a rien à
filtrer.

`event_lines(events)` → `["⚡ <description>", …]`, filtré sur `event_fired`. Sert le
critère « événements aléatoires annoncés » de `food-wars-023`. Il prend des
**événements**, pas une vue : un événement est un fait ponctuel, il n'apparaît nulle
part dans la vue. L'écran s'abonne donc à `MatchSession.events_received`.

### `JudgmentPresenter`

`verdict_lines(view, local_id)` traduit `result = {scores, winner}` en
« Vous / Adversaire / Égalité ». La vue **ne contient pas** l'identité du joueur
local (`you` / `opponents` sont relatifs au lecteur), d'où le `local_id()` exposé
par `MatchSession`. L'ordre remonte explicitement le joueur local en tête : le tri
alphabétique des identifiants le placerait second dans la plupart des cas réels
(`"dummy" < "local"`, `"guest" < "host"`).

`outcome_text(view, local_id)` → `"VICTOIRE"` / `"DÉFAITE"` / `"ÉGALITÉ"` / `"—"`,
le titre de l'écran de fin. Le tiret couvre la vue sans `result` : la phase de
jugement peut être affichée avant que le cœur n'ait statué.

`dish_comparison(view)` → `[{stat, mine, theirs}]`, une ligne par `Stats.KEYS`.
Sert le critère « les deux plats révélés ». Aucun filtre à lever : la vue publique
laissait déjà passer `dish`.

`score_breakdown(db, view)` → `[{criterion, weight, mine, theirs, mine_points,
theirs_points}]`. Sert le critère « détail du score par critère ». Il refait terme à
terme la somme de `JudgmentEngine.score_dish` (`dish[c.id] × c.weight` sur
`db.criteria`) — donc une duplication de règle, gardée par un test qui vérifie que le
détail somme exactement au score calculé par le cœur.

Ni `dish_comparison` ni `score_breakdown` ne prennent de `local_id` : la vue est déjà
relative à son lecteur.

---

## 7. Le point délicat : la jouabilité d'une carte

Griser une carte injouable demande `CardResolver.is_playable()`, qui exige un
`GameState` — l'invité n'en a pas.

Mais le prédicat ne dépend que de quatre choses : `state.phase`, `card.type`,
`card.linked_action`, et le `timeline[exec_index]` **de la cible**. Toutes sont
présentes dans la vue (`phase`, `you.timeline`, `you.exec_index`,
`opponents[id].timeline`, `opponents[id].exec_index`). Le presenter peut donc le
recalculer en une dizaine de lignes.

C'est de la **duplication de règle** dans la présentation, et elle ne doit pas
dériver en silence. Le plan impose donc un **test d'équivalence** GUT : sur un jeu
de scénarios (carte globale en planning / en jugement, carte contextuelle avec
action liée en cours, avec une autre action en cours, hors exécution),
`PlanningPresenter.card_playable(view, card)` doit rendre le même verdict que
`CardResolver.is_playable(state, local_id, card)` sur le **même état**. Le
presenter n'a besoin ni de `db` ni de `local_id` : la vue est déjà relative à son
lecteur (`you` / `opponents`), ce qui suffit à désigner la cible.
Si la règle change dans `core/`, c'est la suite de tests qui le signale.

---

## 8. Limitation connue, assumée

`intent_rejected` est produit par `GameCore.apply_intent` sans identifier son
auteur, et `_broadcast` l'envoie à **tous** les pairs. Un rejet peut donc afficher
un bandeau « action refusée » chez l'adversaire. En grey-box 1v1 c'est tolérable ;
le corriger demanderait d'adresser les événements par destinataire dans
`Protocol`, ce qui n'est pas justifié maintenant. Documenté ici plutôt que corrigé.

---

## 9. Stratégie de tests

| Cible | Ce qu'on teste | Outil |
|---|---|---|
| `view_models/*` | Lignes affichables, constructeurs d'Intentions, activation/grisé, signature de vue | GUT headless |
| Jouabilité des cartes | Équivalence presenter ↔ `CardResolver.is_playable` | GUT headless |
| `NetSession.events_produced` | L'hôte et l'invité reçoivent le même flux d'événements | GUT headless |
| `GameContent.load_db()` | Charge `content/compiled/content.json`, échoue proprement si absent | GUT headless |
| `MatchSession` | Match local complet planning → FINISHED, `_process` pompé à la main | GUT headless |
| Écrans (`lobby`, `planning`, `execution`, `judgment`) | Câblage réel : geste → Intention → cœur → vue → widgets, sur l'autoload et des vues issues de `get_view` | GUT headless |
| Rendu et chemin relais réel | Placement, grisé visible, infobulles, double-clic, deux instances à travers le relais | manuel (`docs/MANUAL-E2E.md`) |

**Les vues de test sont construites via `GameCore.get_view()` sur un état réel**,
jamais écrites à la main : un dict inventé validerait une vue imaginaire.

`MatchSession` est un `Node`, mais il **reste testable en headless** : un test
l'instancie directement (`preload(...).new()`), lui injecte un `ContentDB` de
fixture, appelle `start_local()` et pompe `_process(delta)` à la main jusqu'à
`FINISHED`. Aucun arbre de scène n'est nécessaire.

**Les écrans non plus ne sont pas laissés au manuel.** La rédaction initiale de cette
section les y renvoyait ; l'exécution du plan a montré que c'était une erreur de
cadrage. Un `Control` construit en GDScript s'instancie sous GUT, se monte avec
`add_child_autofree`, reçoit un `item_activated.emit(i)` à la place du double-clic, et
ses widgets se relisent (`get_item_text`, `is_item_disabled`). Un presenter juste dont
personne n'affiche le résultat laisse le critère non satisfait — c'est arrivé deux fois
dans ce plan. Ne restent manuels que le **rendu** proprement dit et le chemin relais
réel entre deux instances.

Conséquence de nommage : le script **ne porte pas** de `class_name MatchSession` —
Godot 4 refuse qu'une classe globale porte le nom d'un autoload. L'autoload
s'appelle `MatchSession`, le script est référencé par chemin dans les tests.

---

## 10. Découpage sur les tickets existants

| Ticket | Contenu |
|---|---|
| **food-wars-021** | `GameContent.load_db()`, `NetSession.events_produced`, `MatchSession` (autoload, mode local + créer/rejoindre), `lobby.tscn`, `match.tscn` (coquille : phase, minuteur, emplacement d'écran) |
| **food-wars-022** | `ViewSignature`, `PlanningPresenter`, `planning_screen.gd` branché dans la coquille, **bandeau de refus d'Intention** (rollback du `Reconciler` rendu visible) |
| **food-wars-023** | `ExecutionPresenter`, `JudgmentPresenter`, test d'équivalence de jouabilité, `execution_screen.gd` et `judgment_screen.gd` — dont **l'annonce des événements aléatoires**, la **révélation des deux plats**, le **détail du score par critère** et le **retour au menu depuis l'écran de fin** |
| **food-wars-024** | Bandeau pause / reprise / abandon réseau, passe complète de bout en bout, `docs/MANUAL-E2E.md` mis à jour |

**Aucun `.tscn` au-delà des deux de 021.** Les trois écrans de phase sont des
`Control` construits en GDScript (§5) : il n'existe ni `planning.tscn`, ni
`execution.tscn`, ni `judgment.tscn`. Un écran instancié en code se teste headless
et ne peut pas dériver silencieusement de son script.

Le socle technique (§2 à §4) atterrit dans **021** : le lobby ne peut pas exister
sans lui.

### Ce que chaque critère d'acceptation exige, et où il est servi

Les critères de 022 et 023 nomment quatre choses que le découpage naïf
« presenters puis écran » ne couvrait pas. Elles sont rattachées explicitement :

| Critère | Tâche |
|---|---|
| 022 — « Intention refusée par l'hôte = retour visuel » | T6, écran de planning (pas T9 : c'est un retour de *règle*, pas une panne réseau) |
| 023 — « Événements aléatoires annoncés à l'écran » | T7 `ExecutionPresenter.event_lines` + T8 écran d'exécution |
| 023 — « Les deux plats révélés en phase de jugement » | T7 `JudgmentPresenter.dish_comparison` + T8 |
| 023 — « Détail du score par critère » | T7 `JudgmentPresenter.score_breakdown` + T8 |
| 023 — « Retour au menu / rejouer depuis l'écran de fin » | T8, bouton sur l'écran de jugement |

Le détail par critère ne demande **aucune** modification de `core/` :
`JudgmentEngine.score_dish` somme `dish[c.id] × c.weight`, et la vue porte déjà
`you.dish` comme `opponents[].dish`. Le presenter refait la même somme, terme à
terme, en lisant `db.criteria`.

---

## 11. Hors périmètre

- Direction artistique, `Theme`, assets, animations, audio.
- Hotseat deux vues côte à côte dans la même fenêtre.
- Exports web / Android / iOS et leur ergonomie tactile.
- Écran d'options, réglage de l'URL du relais autrement qu'une constante
  (`ws://localhost:8080` par défaut, champ éditable dans le lobby).
- Mode Exploration.
