---
type: plan
date: 2026-08-02
milestone: [M5]
aliases: [Plan 4]
tags: [food-wars/plan]
spec: "[[2026-08-02-food-wars-presentation-design]]"
features:
  - "[[food-wars-020]]"
  - "[[food-wars-021]]"
  - "[[food-wars-022]]"
  - "[[food-wars-023]]"
  - "[[food-wars-024]]"
---
# Plan 4 — Couche de présentation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rendre Food Wars **jouable à la main** de bout en bout — lobby (local / créer / rejoindre par code), écran de planning, écran d'exécution, révélation du jugement — sans que `core/` apprenne quoi que ce soit du rendu.

**Architecture:** Un autoload `MatchSession` (`Node`) détient `ContentDB`, le transport et la `NetSession`, et porte la seule boucle de frame du projet ; il absorbe l'asymétrie hôte/invité derrière `view()` / `submit(intent)`. Toute la logique d'affichage vit dans des presenters `RefCounted` **purs** couverts par GUT headless ; les scènes ne font que du câblage. Deux `.tscn` seulement (`lobby`, `match`) — les trois écrans de phase sont des `Control` construits en GDScript et instanciés par la coquille `match`.

**Tech Stack:** Godot 4.5.1 / GDScript, GUT (headless). Aucune nouvelle dépendance.

**Spec de référence :** `docs/superpowers/specs/2026-08-02-food-wars-presentation-design.md`

## Global Constraints

- **`core/` n'est pas modifié.** Aucun `Node`, aucun `get_tree()`, aucun `.tscn` n'y apparaît. Vérification : `grep -rn "extends Node\|get_tree\|\.tscn" core/` doit rester muet.
- **`presentation/match_session.gd` est le seul fichier de `presentation/` autorisé à toucher le *moteur* et le *transport*** : `GameCore`, une instance de `GameState`, `NetSession`, `Protocol`, `Reconciler`, `InMemoryTransport`, `WebSocketTransport`. Vérification : `grep -rln "GameCore\|NetSession\|Protocol\.\|Reconciler\|Transport" presentation/` ne doit remonter que `presentation/match_session.gd`.
- En revanche, le **vocabulaire pur** de `core/` et `content/` est librement utilisable partout dans `presentation/` : `Intents.*`, `Stats.KEYS`, l'énumération `GameState.Phase`, `ContentDB`, `IngredientRes`, `ActionRes`, `CardRes`. Ce sont des constantes et des types de données sans comportement — le contrat que la vue transporte déjà (`view["phase"]` est un `int` de `GameState.Phase`). Interdire cette vocabulaire obligerait à le recopier, donc à le laisser dériver.
- Les changements de `net/` sont **strictement additifs** : les 273 tests Godot existants restent verts, aucun n'est réécrit.
- **Grey-box** : uniquement des `Control` natifs (`Button`, `Label`, `LineEdit`, `ItemList`, `VBoxContainer`, `HBoxContainer`, `PanelContainer`). Zéro asset, zéro `Theme`, zéro animation.
- Le script d'autoload **ne porte pas** de `class_name MatchSession` : Godot 4 refuse qu'une classe globale porte le nom d'un autoload. Les tests le chargent par chemin (`preload("res://presentation/match_session.gd")`).
- Les vues de test sont **toujours** construites via `GameCore.get_view()` sur un état réel, jamais écrites à la main.
- Les bornes de partie (`ingredients_max`, `timeline_max`, budget) ne sont pas dans la vue : les presenters les lisent dans `db.match_config` (`MatchConfigRes.ingredients_per_player_max`, `.timeline_actions_max`).
- Noms d'affichage : les Resources exposent **`display_name`**, pas `name`.
- Binaire Godot : `C:\Users\Kamil\bin\godot` (Git Bash : `/c/Users/Kamil/bin/godot`), version 4.5.1.
- Suite complète : `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit` ; un seul fichier : ajouter `-gtest=res://tests/<fichier>.gd`.
- **Après l'ajout de tout script `class_name`, lancer `godot --headless --import` UNE fois avant GUT**, sinon « Identifier not declared ».
- GUT émet un bruit non fatal `SCRIPT ERROR ... NavigationServer*Manager` : l'ignorer, juger sur les lignes « Passing Tests » / « All tests passed! ».
- **GUT 9.5 fait échouer tout test qui déclenche un `push_error` non déclaré** (« Unexpected Errors »). Un test qui exerce volontairement un chemin d'erreur doit l'affirmer avec `assert_push_error("<fragment du message>")`, ce qui marque l'erreur traitée. C'est préférable à la tolérance : l'échec bruyant devient une assertion, et le rendre silencieux casserait le test. (Constaté à l'exécution de T1 ; le plan annonçait à tort que le `push_error` n'échouerait pas.)
- Indentation **4 espaces**. Versionner les sidecars `.gd.uid` générés à l'import.
- Messages de commit en français, préfixe conventionnel (`feat(presentation):`, `test(...)`, `docs(...)`).

---

## File Structure

**À créer :**
- `content/game_content.gd` — `GameContent.load_db()`, chemin de chargement du contenu réel (production).
- `presentation/match_session.gd` — autoload : `ContentDB` + transport + `NetSession`, boucle de frame, façade `view()` / `submit()`.
- `presentation/view_models/view_signature.gd` — empreinte du contenu affichable d'une vue (hors minuteur).
- `presentation/view_models/planning_presenter.gd` — catalogue, sélection, main, plat, jouabilité des cartes, constructeurs d'Intentions.
- `presentation/view_models/execution_presenter.gd` — progression de la timeline, état de l'adversaire.
- `presentation/view_models/judgment_presenter.gd` — verdict lisible.
- `presentation/scenes/lobby.tscn` + `lobby.gd` — trois entrées : Local / Créer / Rejoindre.
- `presentation/scenes/match.tscn` + `match.gd` — coquille : phase, minuteur, bandeau, emplacement d'écran.
- `presentation/scenes/planning_screen.gd` — `Control` construit en code.
- `presentation/scenes/execution_screen.gd` — idem.
- `presentation/scenes/judgment_screen.gd` — idem.
- `tests/test_game_content.gd`, `tests/test_match_session.gd`, `tests/test_view_signature.gd`, `tests/test_planning_presenter.gd`, `tests/test_card_playability_equivalence.gd`, `tests/test_execution_presenter.gd`, `tests/test_judgment_presenter.gd`.

**À modifier :**
- `net/net_session.gd` — ajout du signal `events_produced` (additif).
- `tests/test_net_session.gd` — nouveaux cas (additifs).
- `project.godot` — autoload `MatchSession`, `run/main_scene`.
- `docs/MANUAL-E2E.md` — checklist étendue à la couche de présentation.

**Ordre & dépendances :** T1 (contenu) et T2 (signal net) sont indépendants → T3 (`MatchSession`) dépend des deux → T4 (lobby + coquille) dépend de T3. T5 (presenters planning) dépend de rien d'autre que le cœur ; T6 (écran planning) dépend de T4 + T5. T7 (presenters exécution/jugement) dépend de T5 pour `card_playable`. T8 dépend de T6 + T7. T9 dépend de tout.

**Correspondance tickets :** T1–T4 → `food-wars-021` · T5–T6 → `food-wars-022` · T7–T8 → `food-wars-023` · T9 → `food-wars-024`.

---

## Task 1 : `GameContent` — chargement du contenu de production

`MatchContent.db()` est une **fixture de test** (`tests/fixtures/match_content.gd`) construite depuis `ValidContent.make()`. Il n'existe aucun chemin de chargement du contenu réel compilé. C'est ce qui manque au jeu pour démarrer.

**Files:**
- Create: `content/game_content.gd`
- Test: `tests/test_game_content.gd`

**Interfaces:**
- Consumes: `ContentLoader.load_from_json_file(path) -> LoadResult` (`.ok`, `.db`, `.errors`).
- Produces: `GameContent.load_db(path := GameContent.CONTENT_PATH) -> ContentDB` ; `GameContent.CONTENT_PATH := "res://content/compiled/content.json"`.

- [ ] **Step 1: Écrire le test qui échoue**

Créer `tests/test_game_content.gd` :

```gdscript
extends GutTest

const PATH := "res://content/compiled/content.json"

func test_load_db_charge_le_contenu_compile():
    if not FileAccess.file_exists(PATH):
        pending("content.json non généré — lancer python scripts/build_content.py")
        return
    var db := GameContent.load_db()
    assert_true(db.ingredients.has("tomate"), "l'ingrédient 'tomate' doit être chargé")
    assert_true(db.cards.has("card_saboter"), "la carte 'card_saboter' doit être chargée")
    assert_not_null(db.match_config, "match_config doit être chargé")

func test_load_db_sur_fichier_absent_rend_une_db_vide_sans_planter():
    # Chemin volontairement inexistant : on veut un échec bruyant mais pas un crash.
    var db := GameContent.load_db("res://content/compiled/inexistant.json")
    assert_eq(db.ingredients.size(), 0, "db vide plutôt qu'un plantage")
```

- [ ] **Step 2: Lancer le test pour vérifier qu'il échoue**

Run : `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gtest=res://tests/test_game_content.gd -gexit`
Expected : ÉCHEC — « Identifier "GameContent" not declared in the current scope ».

- [ ] **Step 3: Écrire l'implémentation minimale**

Créer `content/game_content.gd` :

```gdscript
class_name GameContent
extends RefCounted

# Chemin de chargement du contenu de PRODUCTION. Les tests utilisent la fixture
# MatchContent ; ceci est ce que charge le jeu au démarrage.
const CONTENT_PATH := "res://content/compiled/content.json"

static func load_db(path: String = CONTENT_PATH) -> ContentDB:
    var res := ContentLoader.load_from_json_file(path)
    if not res.ok:
        push_error("Contenu injouable (%s) : %s — lancer `python scripts/build_content.py`"
            % [path, str(res.errors)])
    return res.db
```

- [ ] **Step 4: Importer puis lancer le test pour vérifier qu'il passe**

Run : `godot --headless --import` puis
`godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gtest=res://tests/test_game_content.gd -gexit`
Expected : PASS (2 tests). Le second test exerce volontairement le chemin d'erreur : il **doit** contenir `assert_push_error("Contenu injouable")`, sinon GUT 9.5 le fait échouer avec « Unexpected Errors » (voir les contraintes globales).

- [ ] **Step 5: Lancer la suite complète (aucune régression)**

Run : `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit`
Expected : « All tests passed! », 275 tests (273 + 2).

- [ ] **Step 6: Commit**

```bash
git add content/game_content.gd content/game_content.gd.uid tests/test_game_content.gd tests/test_game_content.gd.uid
git commit -m "feat(content): GameContent.load_db — chargement du contenu compilé en production"
```

---

## Task 2 : `NetSession.events_produced` — l'hôte voit enfin ses propres événements

Aujourd'hui `host_apply_local()` et `host_tick()` appellent `_broadcast(res.events)` puis **jettent** `res.events` : l'hôte ne peut afficher ni `judged`, ni `match_finished`, ni `card_played`, ni `intent_rejected`. Bloquant pour l'écran de jugement.

**Files:**
- Modify: `net/net_session.gd` (ajout d'un signal + deux émissions)
- Test: `tests/test_net_session.gd` (étendre)

**Interfaces:**
- Consumes: `InMemoryTransport.pair(host_id, guest_id) -> Array`, `NetSession.create_host/create_guest`, `Intents.*`.
- Produces: `signal events_produced(events: Array)` sur `NetSession`, émis **uniquement quand la liste n'est pas vide**, côté hôte comme côté invité.

- [ ] **Step 1: Écrire les tests qui échouent**

Ajouter à la fin de `tests/test_net_session.gd` :

```gdscript
func test_hote_emet_events_produced_sur_intent_local():
    var state := GameCore.start_match(_db, _db.match_config, 7, ["p0", "p1"])
    var pair := InMemoryTransport.pair("p0", "p1")
    var host := NetSession.create_host(_db, state, pair[0], "p0", ["p1"])
    var seen: Array = []
    host.events_produced.connect(func(evs): seen.append_array(evs))
    host.host_apply_local({"type": Intents.ADD_INGREDIENT, "ingredient_id": "tomate"})
    assert_eq(seen.size(), 1, "l'hôte reçoit son propre événement")
    assert_eq(String(seen[0]["type"]), "ingredient_added")

func test_invite_emet_events_produced_sur_message_events():
    var state := GameCore.start_match(_db, _db.match_config, 7, ["p0", "p1"])
    var pair := InMemoryTransport.pair("p0", "p1")
    var host := NetSession.create_host(_db, state, pair[0], "p0", ["p1"])
    var guest := NetSession.create_guest(_db, pair[1], "p1", "p0")
    var seen: Array = []
    guest.events_produced.connect(func(evs): seen.append_array(evs))
    host.host_apply_local({"type": Intents.ADD_ACTION, "action_id": "cuire"})
    assert_eq(seen.size(), 1, "l'invité reçoit le même flux")
    assert_eq(String(seen[0]["type"]), "action_added")

func test_events_produced_ne_part_pas_sur_liste_vide():
    var state := GameCore.start_match(_db, _db.match_config, 7, ["p0", "p1"])
    var pair := InMemoryTransport.pair("p0", "p1")
    var host := NetSession.create_host(_db, state, pair[0], "p0", ["p1"])
    var count := [0]
    host.events_produced.connect(func(_evs): count[0] += 1)
    host.host_resync()   # _broadcast([]) : resync sans événement
    assert_eq(count[0], 0, "un resync vide ne doit pas réveiller l'UI")
```

- [ ] **Step 2: Lancer les tests pour vérifier qu'ils échouent**

Run : `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gtest=res://tests/test_net_session.gd -gexit`
Expected : ÉCHEC — « Invalid access to property or key 'events_produced' ».

- [ ] **Step 3: Écrire l'implémentation minimale**

Dans `net/net_session.gd`, ajouter le signal sous les signaux existants :

```gdscript
signal events_produced(events: Array)
```

Puis émettre côté hôte, en tête de `_broadcast` :

```gdscript
func _broadcast(events: Array) -> void:
    if not events.is_empty():
        events_produced.emit(events)
    _tick_id += 1
    for pid in _peers:
        _transport.send(pid, Protocol.build_events(events))
        var view := GameCore.get_view(_db, _state, pid)
        _transport.send(pid, Protocol.build_snapshot(view, _tick_id, int(_last_seq.get(pid, 0))))
```

Et côté invité, dans `_on_guest_message` :

```gdscript
        Protocol.KIND_EVENTS:
            last_events = Protocol.read_events(msg)
            if not last_events.is_empty():
                events_produced.emit(last_events)
```

- [ ] **Step 4: Lancer les tests pour vérifier qu'ils passent**

Run : `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gtest=res://tests/test_net_session.gd -gexit`
Expected : PASS, tous les cas du fichier (anciens inclus).

- [ ] **Step 5: Mettre à jour le test de contrat, que cette tâche rend caduc**

`tests/test_presentation_plan4_contract.gd` contient
`test_events_produced_serait_bien_un_ajout_strictement_nouveau`, écrit lors de la
vérification IVVQ du ticket 020 : il affirme que le nom `events_produced` est **libre**.
Cette tâche vient précisément de l'occuper, donc le test bascule au rouge — c'est son
travail. Il ne faut pas le supprimer mais l'inverser : ce qu'on veut désormais figer,
c'est que le signal existe et que rien d'existant n'a été écrasé. Remplacer les deux
lignes de l'assertion `assert_false` par :

```gdscript
    assert_true(taken.has("events_produced"),
        "T2 du plan 4 ajoute events_produced à NetSession")
```

et renommer la fonction en `test_events_produced_existe_et_reste_un_ajout_additif()`.
Le reste du test (les signaux `session_paused` / `session_resumed` / `session_aborted`
et la propriété `last_events` toujours présents) est ce qui vérifie l'additivité :
ne rien y toucher.

- [ ] **Step 6: Lancer la suite complète (le changement est additif)**

Run : `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit`
Expected : « All tests passed! », 278 tests.

- [ ] **Step 7: Commit**

```bash
git add net/net_session.gd tests/test_net_session.gd tests/test_presentation_plan4_contract.gd
git commit -m "feat(net): signal events_produced — l'hôte et l'invité reçoivent le même flux d'événements"
```

---

## Task 3 : `MatchSession` — l'autoload qui tient la session et la boucle de frame

**Files:**
- Create: `presentation/match_session.gd`
- Test: `tests/test_match_session.gd`

**Interfaces:**
- Consumes: `GameContent.load_db()` (T1), `NetSession.events_produced` (T2), `GameCore.start_match`, `InMemoryTransport.pair`, `WebSocketTransport`, `Intents`.
- Produces (API consommée par toutes les scènes) :
  - `boot(db: ContentDB) -> void` — injection de contenu (les tests s'en servent ; `_ready` charge sinon `GameContent.load_db()`)
  - `start_local(time_scale := 1.0, seed_value := -1) -> void`
  - `create_room(url := "ws://localhost:8080") -> void`
  - `join_room(code: String, url := "ws://localhost:8080") -> void`
  - `view() -> Dictionary` · `submit(intent: Dictionary) -> void` · `db() -> ContentDB` · `local_id() -> String` · `is_host() -> bool` · `leave() -> void` · `default_relay_url() -> String`
  - signaux : `room_created(code: String)`, `match_started(is_host: bool)`, `view_updated(view: Dictionary)`, `events_received(events: Array)`, `session_paused(peer_id: String)`, `session_resumed(peer_id: String)`, `session_ended(reason: String)`

- [ ] **Step 1: Écrire le test qui échoue**

Créer `tests/test_match_session.gd` :

```gdscript
extends GutTest

const MatchSessionScript := preload("res://presentation/match_session.gd")

func _make() -> Node:
    var ms = MatchSessionScript.new()
    autofree(ms)
    ms.boot(MatchContent.db())
    return ms

func test_mode_local_demarre_en_planning_chez_l_hote():
    var ms := _make()
    ms.start_local(1.0, 1234)
    assert_true(ms.is_host(), "le mode local est toujours hôte")
    assert_eq(ms.local_id(), "local")
    assert_eq(int(ms.view()["phase"]), GameState.Phase.PLANNING)

func test_submit_applique_l_intent_du_joueur_local():
    var ms := _make()
    ms.start_local(1.0, 1234)
    ms.submit({"type": Intents.ADD_INGREDIENT, "ingredient_id": "boeuf"})
    assert_eq(ms.view()["you"]["ingredients"], ["boeuf"])

func test_l_adversaire_factice_est_deja_pret_donc_ready_bascule_en_execution():
    var ms := _make()
    ms.start_local(1.0, 1234)
    ms.submit({"type": Intents.SET_READY, "ready": true})
    assert_eq(int(ms.view()["phase"]), GameState.Phase.EXECUTION,
        "les deux joueurs prêts → exécution, sans attendre le minuteur")

func test_match_local_complet_jusqu_a_finished():
    var ms := _make()
    ms.start_local(1.0, 1234)
    ms.submit({"type": Intents.ADD_INGREDIENT, "ingredient_id": "boeuf"})
    ms.submit({"type": Intents.ADD_ACTION, "action_id": "cuire"})
    ms.submit({"type": Intents.SET_READY, "ready": true})
    var guard := 0
    while int(ms.view()["phase"]) != GameState.Phase.FINISHED and guard < 100000:
        ms._process(1.0)
        guard += 1
    assert_eq(int(ms.view()["phase"]), GameState.Phase.FINISHED, "le match local se termine")
    assert_true((ms.view()["result"] as Dictionary).has("winner"), "un vainqueur est calculé")

func test_view_updated_part_a_chaque_frame():
    var ms := _make()
    ms.start_local(1.0, 1234)
    var count := [0]
    ms.view_updated.connect(func(_v): count[0] += 1)
    ms._process(0.016)
    ms._process(0.016)
    assert_eq(count[0], 2)

func test_events_received_relaie_les_evenements_du_coeur():
    var ms := _make()
    ms.start_local(1.0, 1234)
    var seen: Array = []
    ms.events_received.connect(func(evs): seen.append_array(evs))
    ms.submit({"type": Intents.ADD_INGREDIENT, "ingredient_id": "tomate"})
    assert_true(seen.size() >= 1, "l'UI reçoit les événements")
    assert_eq(String(seen[0]["type"]), "ingredient_added")

func test_leave_remet_la_session_a_zero():
    var ms := _make()
    ms.start_local(1.0, 1234)
    ms.leave()
    assert_eq(ms.view(), {}, "plus de session → vue vide")
    ms._process(0.016)   # ne doit pas planter
```

- [ ] **Step 2: Lancer le test pour vérifier qu'il échoue**

Run : `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gtest=res://tests/test_match_session.gd -gexit`
Expected : ÉCHEC — le `preload` de `res://presentation/match_session.gd` ne résout pas (fichier absent).

- [ ] **Step 3: Écrire l'implémentation minimale**

Créer `presentation/match_session.gd` :

```gdscript
extends Node

# PAS de `class_name` : Godot 4 refuse qu'une classe globale porte le nom d'un
# autoload. Cet autoload s'appelle MatchSession ; les tests chargent ce script
# par chemin.
#
# Seul fichier de presentation/ autorisé à connaître GameCore, NetSession et les
# transports. Les écrans ne parlent qu'à view() / submit() / db() et aux signaux.

signal room_created(code: String)
signal match_started(is_host: bool)
signal view_updated(view: Dictionary)
signal events_received(events: Array)
signal session_paused(peer_id: String)
signal session_resumed(peer_id: String)
signal session_ended(reason: String)

const DEFAULT_RELAY_URL := "ws://localhost:8080"

var _db: ContentDB = null
var _transport: ITransport = null
var _session: NetSession = null
var _dummy: NetSession = null        # mode local uniquement
var _is_host: bool = false
var _local_id: String = ""
var _time_scale: float = 1.0

func _ready() -> void:
    if _db == null:
        _db = GameContent.load_db()

# Injection de contenu (tests). En jeu, _ready charge le contenu compilé.
func boot(content_db: ContentDB) -> void:
    _db = content_db

func db() -> ContentDB:
    return _db

func local_id() -> String:
    return _local_id

func is_host() -> bool:
    return _is_host

func default_relay_url() -> String:
    return DEFAULT_RELAY_URL

func view() -> Dictionary:
    if _session == null:
        return {}
    if _is_host:
        return _session.host_view()
    return _session.reconciler.current_view()

func submit(intent: Dictionary) -> void:
    if _session == null:
        return
    if _is_host:
        _session.host_apply_local(intent)
    else:
        _session.send_intent(intent)

func leave() -> void:
    _session = null
    _dummy = null
    _transport = null
    _is_host = false
    _local_id = ""
    _time_scale = 1.0

# --- Mode local : boucle hôte + invité factice en mémoire ---
# Même NetSession, même Protocol, même Reconciler que le vrai réseau : seul le
# transport change. L'adversaire se déclare prêt et ne fait plus rien.
func start_local(time_scale: float = 1.0, seed_value: int = -1) -> void:
    var s: int = seed_value if seed_value >= 0 else int(randi())
    _time_scale = time_scale
    _is_host = true
    _local_id = "local"
    var p := InMemoryTransport.pair("local", "dummy")
    _transport = p[0]
    var state := GameCore.start_match(_db, _db.match_config, s, ["local", "dummy"])
    _session = NetSession.create_host(_db, state, p[0], "local", ["dummy"])
    _dummy = NetSession.create_guest(_db, p[1], "dummy", "local")
    _wire(_session)
    _dummy.send_intent({"type": Intents.SET_READY, "ready": true})
    match_started.emit(true)

# --- Réseau réel via le relais ---
func create_room(url: String = DEFAULT_RELAY_URL) -> void:
    _open_socket(url, "", true)

func join_room(code: String, url: String = DEFAULT_RELAY_URL) -> void:
    _open_socket(url, code, false)

func _open_socket(url: String, code: String, create: bool) -> void:
    _time_scale = 1.0
    var t := WebSocketTransport.new()
    _transport = t
    t.room_created.connect(func(c: String): room_created.emit(c))
    t.relay_error.connect(func(r: String): session_ended.emit("relais : " + r))
    t.room_ready.connect(_on_room_ready)
    if create:
        t.connect_create(url)
    else:
        t.connect_join(url, code)

func _on_room_ready(role: int, seed_value: int, _opponent_id: String) -> void:
    _is_host = role == WebSocketTransport.ROLE_HOST
    if _is_host:
        _local_id = "host"
        var state := GameCore.start_match(_db, _db.match_config, seed_value, ["host", "guest"])
        _session = NetSession.create_host(_db, state, _transport, "host", ["guest"])
    else:
        _local_id = "guest"
        _session = NetSession.create_guest(_db, _transport, "guest", "host")
    _wire(_session)
    match_started.emit(_is_host)

func _wire(s: NetSession) -> void:
    s.events_produced.connect(func(evs: Array): events_received.emit(evs))
    s.session_paused.connect(func(pid: String): session_paused.emit(pid))
    s.session_resumed.connect(func(pid: String): session_resumed.emit(pid))
    s.session_aborted.connect(func(r: String): session_ended.emit(r))

# Seule boucle de frame du projet.
func _process(delta: float) -> void:
    if _transport == null:
        return
    var d: float = delta * _time_scale
    # Le transport est sondé AVANT toute session : c'est lui qui livre room_ready.
    _transport.poll(d)
    if _session == null:
        return
    if _is_host and _session.host_state().phase != GameState.Phase.FINISHED:
        _session.host_tick(d)
    view_updated.emit(view())
```

- [ ] **Step 4: Importer puis lancer le test pour vérifier qu'il passe**

Run : `godot --headless --import` puis
`godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gtest=res://tests/test_match_session.gd -gexit`
Expected : PASS (7 tests).

- [ ] **Step 5: Lancer la suite complète**

Run : `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit`
Expected : « All tests passed! », 285 tests.

- [ ] **Step 6: Commit**

```bash
git add presentation/match_session.gd presentation/match_session.gd.uid tests/test_match_session.gd tests/test_match_session.gd.uid
git commit -m "feat(presentation): autoload MatchSession — façade de session et boucle de frame"
```

---

## Task 4 : `lobby.tscn` + coquille `match.tscn` — le jeu démarre

Fin du ticket `food-wars-021` : on lance Godot, on clique « Partie locale », un match démarre et on voit la phase et le minuteur avancer. Les écrans de phase arrivent aux tâches suivantes.

**Files:**
- Create: `presentation/scenes/lobby.tscn`, `presentation/scenes/lobby.gd`, `presentation/scenes/match.tscn`, `presentation/scenes/match.gd`
- Modify: `project.godot`

**Interfaces:**
- Consumes: l'autoload `MatchSession` (T3).
- Produces: `match.gd` expose le point d'extension `_screen_for(phase: int) -> Control`, réécrit par T6 puis T8, et appelle `refresh(view: Dictionary)` sur l'écran courant s'il possède cette méthode. `lobby.gd` n'expose rien.

- [ ] **Step 1: Déclarer l'autoload et la scène principale**

Dans `project.godot`, ajouter la section `[autoload]` et compléter `[application]` :

```
[application]

config/name="Food Wars"
config/features=PackedStringArray("4.5")
run/main_scene="res://presentation/scenes/lobby.tscn"

[autoload]

MatchSession="*res://presentation/match_session.gd"
```

Le `*` rend l'autoload actif (instancié comme nœud), pas seulement préchargé.

- [ ] **Step 2: Écrire `lobby.gd`**

Créer `presentation/scenes/lobby.gd` :

```gdscript
extends Control

# Grey-box : toute la hiérarchie de Control est construite en code. Le .tscn ne
# contient qu'un nœud racine portant ce script.

const MATCH_SCENE := "res://presentation/scenes/match.tscn"

var _url_input: LineEdit
var _code_input: LineEdit
var _status: Label

func _ready() -> void:
    _build()
    MatchSession.room_created.connect(_on_room_created)
    MatchSession.match_started.connect(_on_match_started)
    MatchSession.session_ended.connect(_on_session_ended)

func _build() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    var box := VBoxContainer.new()
    box.set_anchors_preset(Control.PRESET_CENTER)
    box.custom_minimum_size = Vector2(420, 0)
    add_child(box)

    var title := Label.new()
    title.text = "FOOD WARS"
    box.add_child(title)

    var local_btn := Button.new()
    local_btn.text = "Partie locale (sans relais)"
    local_btn.pressed.connect(_on_local_pressed)
    box.add_child(local_btn)

    var url_row := HBoxContainer.new()
    var url_label := Label.new()
    url_label.text = "Relais :"
    _url_input = LineEdit.new()
    _url_input.text = MatchSession.default_relay_url()
    _url_input.custom_minimum_size = Vector2(240, 0)
    url_row.add_child(url_label)
    url_row.add_child(_url_input)
    box.add_child(url_row)

    var create_btn := Button.new()
    create_btn.text = "Créer une room"
    create_btn.pressed.connect(_on_create_pressed)
    box.add_child(create_btn)

    var join_row := HBoxContainer.new()
    _code_input = LineEdit.new()
    _code_input.placeholder_text = "CODE"
    _code_input.custom_minimum_size = Vector2(120, 0)
    var join_btn := Button.new()
    join_btn.text = "Rejoindre"
    join_btn.pressed.connect(_on_join_pressed)
    join_row.add_child(_code_input)
    join_row.add_child(join_btn)
    box.add_child(join_row)

    _status = Label.new()
    _status.text = ""
    box.add_child(_status)

func _on_local_pressed() -> void:
    # time_scale 6 : une partie de démonstration en ~1 min au lieu de 6,5.
    _status.text = "Partie locale…"
    MatchSession.start_local(6.0)

func _on_create_pressed() -> void:
    _status.text = "Connexion au relais…"
    MatchSession.create_room(_url_input.text)

func _on_join_pressed() -> void:
    _status.text = "Connexion au relais…"
    MatchSession.join_room(_code_input.text.strip_edges(), _url_input.text)

func _on_room_created(code: String) -> void:
    _status.text = "Code de room : %s — en attente de l'adversaire" % code

func _on_match_started(is_host: bool) -> void:
    _status.text = "Match démarré (%s)" % ("hôte" if is_host else "invité")
    get_tree().change_scene_to_file(MATCH_SCENE)

func _on_session_ended(reason: String) -> void:
    _status.text = "Session terminée : %s" % reason
```

- [ ] **Step 3: Écrire `match.gd` (coquille)**

Créer `presentation/scenes/match.gd` :

```gdscript
extends Control

# Coquille de match : en-tête (phase + minuteur), bandeau d'état, et un
# emplacement dans lequel on échange l'écran de la phase courante. Aucune règle
# de jeu ici — uniquement de l'aiguillage.

const LOBBY_SCENE := "res://presentation/scenes/lobby.tscn"

const PHASE_NAMES := {
    GameState.Phase.PLANNING: "PLANNING",
    GameState.Phase.EXECUTION: "EXÉCUTION",
    GameState.Phase.JUDGMENT: "JUGEMENT",
    GameState.Phase.FINISHED: "TERMINÉ",
}

var _header: Label
var _banner: Label
var _slot: VBoxContainer
var _screen: Control = null
var _screen_phase: int = -1

func _ready() -> void:
    _build()
    MatchSession.view_updated.connect(_on_view_updated)

func _build() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    var box := VBoxContainer.new()
    box.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(box)

    _header = Label.new()
    _header.text = "—"
    box.add_child(_header)

    _banner = Label.new()
    _banner.text = ""
    box.add_child(_banner)

    _slot = VBoxContainer.new()
    _slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
    box.add_child(_slot)

func _on_view_updated(view: Dictionary) -> void:
    if view.is_empty():
        return
    var phase: int = int(view.get("phase", GameState.Phase.PLANNING))
    _header.text = "%s — %d s" % [
        String(PHASE_NAMES.get(phase, "?")),
        int(ceil(float(view.get("phase_time_left", 0.0)))),
    ]
    if phase != _screen_phase:
        _screen_phase = phase
        _swap_screen(_screen_for(phase))
    if _screen != null and _screen.has_method("refresh"):
        _screen.refresh(view)

# Remplacé aux tâches 6 et 8 par les vrais écrans. Pour l'instant : rien.
func _screen_for(_phase: int) -> Control:
    return null

func _swap_screen(screen: Control) -> void:
    if _screen != null:
        _slot.remove_child(_screen)
        _screen.queue_free()
    _screen = screen
    if _screen != null:
        _slot.add_child(_screen)
```

- [ ] **Step 4: Écrire les deux `.tscn`**

Créer `presentation/scenes/lobby.tscn` :

```
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://presentation/scenes/lobby.gd" id="1_lobby"]

[node name="Lobby" type="Control"]
layout_mode = 3
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
script = ExtResource("1_lobby")
```

Créer `presentation/scenes/match.tscn` :

```
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://presentation/scenes/match.gd" id="1_match"]

[node name="Match" type="Control"]
layout_mode = 3
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
script = ExtResource("1_match")
```

- [ ] **Step 5: Vérifier que la suite headless reste verte**

L'autoload est désormais instancié dans **tous** les runs, y compris GUT : il charge le contenu compilé au démarrage.

Run : `godot --headless --import` puis `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit`
Expected : « All tests passed! », 285 tests. Si `content/compiled/content.json` manque, `tests/test_game_content.gd` bascule en `pending()` sur son premier cas — lancer alors `python scripts/build_content.py`.

- [ ] **Step 6: Vérification manuelle**

Run : `godot` (sans `--headless`, depuis la racine du projet).
Attendu :
1. Le lobby s'affiche avec le titre, les trois entrées et le champ de relais pré-rempli `ws://localhost:8080`.
2. Cliquer « Partie locale » → bascule sur l'écran de match ; l'en-tête affiche `PLANNING — 150 s` puis un décompte qui descend (à vitesse ×6).
3. Laisser tourner : l'en-tête passe à `EXÉCUTION`, puis `JUGEMENT`, puis `TERMINÉ`. Le corps de l'écran reste vide — c'est attendu à ce stade.

- [ ] **Step 7: Commit**

```bash
git add presentation/scenes project.godot
git commit -m "feat(presentation): lobby (local/créer/rejoindre) + coquille de match"
```

---

## Task 5 : `ViewSignature` + `PlanningPresenter`

Toute la logique de l'écran de planning, en `RefCounted` purs et testés. Aucun `Node` ici.

**Files:**
- Create: `presentation/view_models/view_signature.gd`, `presentation/view_models/planning_presenter.gd`
- Test: `tests/test_view_signature.gd`, `tests/test_planning_presenter.gd`

**Interfaces:**
- Consumes: `GameCore.get_view(db, state, viewer_id) -> Dictionary` ; `db.match_config` (`MatchConfigRes`) ; `CardRes.Type` / `CardRes.Target` / `display_name` / `linked_action`.
- Produces :
  - `ViewSignature.of(view: Dictionary) -> String`
  - `PlanningPresenter.budget_text(view) -> String`
  - `PlanningPresenter.ingredient_catalog(db, view) -> Array` de `{id, name, cost, affordable}`
  - `PlanningPresenter.chosen_ingredients(db, view) -> Array` de `{index, id, name, cost}`
  - `PlanningPresenter.action_catalog(db, view) -> Array` de `{id, name, addable}`
  - `PlanningPresenter.timeline_rows(db, view) -> Array` de `{index, id, name}`
  - `PlanningPresenter.dish_rows(view) -> Array` de `{key, value}`
  - `PlanningPresenter.hand_rows(db, view) -> Array` de `{card_id, name, playable, reason}`
  - `PlanningPresenter.card_playable(view, card: CardRes) -> Dictionary` `{ok, error}`
  - `PlanningPresenter.ready_button_text(view) -> String`
  - constructeurs d'Intentions : `add_ingredient(id)`, `remove_ingredient(index)`, `add_action(id)`, `remove_action(index)`, `play_card(card_id)`, `toggle_ready(view)`

- [ ] **Step 1: Écrire les tests de `ViewSignature`**

Créer `tests/test_view_signature.gd` :

```gdscript
extends GutTest

var _db: ContentDB

func before_all():
    _db = MatchContent.db()

func _view() -> Dictionary:
    var state := GameCore.start_match(_db, _db.match_config, 99, ["p0", "p1"])
    return GameCore.get_view(_db, state, "p0")

func test_deux_vues_identiques_ont_la_meme_signature():
    assert_eq(ViewSignature.of(_view()), ViewSignature.of(_view()))

func test_le_minuteur_ne_change_pas_la_signature():
    var state := GameCore.start_match(_db, _db.match_config, 99, ["p0", "p1"])
    var before := ViewSignature.of(GameCore.get_view(_db, state, "p0"))
    state.phase_time_left -= 1.0
    assert_eq(ViewSignature.of(GameCore.get_view(_db, state, "p0")), before,
        "seul le minuteur a bougé : rien à redessiner")

func test_ajouter_un_ingredient_change_la_signature():
    var state := GameCore.start_match(_db, _db.match_config, 99, ["p0", "p1"])
    var before := ViewSignature.of(GameCore.get_view(_db, state, "p0"))
    GameCore.apply_intent(_db, state, "p0", {"type": Intents.ADD_INGREDIENT, "ingredient_id": "tomate"})
    assert_ne(ViewSignature.of(GameCore.get_view(_db, state, "p0")), before)

func test_un_changement_chez_l_adversaire_change_la_signature():
    var state := GameCore.start_match(_db, _db.match_config, 99, ["p0", "p1"])
    var before := ViewSignature.of(GameCore.get_view(_db, state, "p0"))
    GameCore.apply_intent(_db, state, "p1", {"type": Intents.ADD_ACTION, "action_id": "cuire"})
    assert_ne(ViewSignature.of(GameCore.get_view(_db, state, "p0")), before)

func test_un_plat_qui_change_change_la_signature():
    # Le piège que ce test garde : une carte jouée ou un event_fired modifie les
    # stats du plat SANS toucher aux ingrédients ni à la timeline. Si `dish`
    # n'entrait pas dans la signature, l'écran garderait un plat périmé.
    # `dish` n'est pas stocké : `Dish.compute` le dérive des ingrédients, des
    # actions déjà exécutées et de `stat_modifiers`. C'est ce dernier que touchent
    # les cartes et les événements — on le mute donc directement, comme eux.
    var state := GameCore.start_match(_db, _db.match_config, 99, ["p0", "p1"])
    var before := ViewSignature.of(GameCore.get_view(_db, state, "p0"))
    var you: PlayerState = state.players["p0"]
    you.stat_modifiers[Stats.KEYS[0]] = int(you.stat_modifiers.get(Stats.KEYS[0], 0)) + 5
    assert_ne(ViewSignature.of(GameCore.get_view(_db, state, "p0")), before,
        "le plat fait partie du contenu affichable")

func test_vue_vide_donne_signature_vide():
    assert_eq(ViewSignature.of({}), "")
```

- [ ] **Step 2: Lancer pour vérifier l'échec**

Run : `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gtest=res://tests/test_view_signature.gd -gexit`
Expected : ÉCHEC — « Identifier "ViewSignature" not declared ».

- [ ] **Step 3: Implémenter `ViewSignature`**

Créer `presentation/view_models/view_signature.gd` :

```gdscript
class_name ViewSignature
extends RefCounted

# Empreinte du contenu AFFICHABLE d'une vue, minuteur exclu. MatchSession émet
# view_updated à chaque frame (phase_time_left bouge en continu) ; un écran qui
# reconstruirait ses listes à chaque émission clignoterait et perdrait la
# sélection en cours. Signature identique ⇒ rien à redessiner.
static func of(view: Dictionary) -> String:
    if view.is_empty():
        return ""
    var you: Dictionary = view.get("you", {})
    var parts: Array = [
        str(view.get("phase", -1)),
        str(you.get("budget_left", 0)),
        ",".join(PackedStringArray(you.get("ingredients", []))),
        ",".join(PackedStringArray(you.get("timeline", []))),
        ",".join(PackedStringArray(you.get("hand", []))),
        str(you.get("ready", false)),
        str(you.get("exec_index", 0)),
        # Le plat DOIT entrer dans la signature : une carte jouée ou un event_fired
        # modifie les stats sans toucher ni la timeline ni les ingrédients. Sans
        # cette ligne, la ligne « Plat » reste figée à l'écran alors que le score
        # bouge — le joueur verrait un plat faux jusqu'au prochain autre changement.
        JSON.stringify(you.get("dish", {})),
        JSON.stringify(view.get("result", {})),
    ]
    var opponents: Dictionary = view.get("opponents", {})
    var ids: Array = opponents.keys()
    ids.sort()
    for id in ids:
        var o: Dictionary = opponents[id]
        parts.append("%s/%s/%s/%s/%s/%s/%s" % [
            String(id),
            ",".join(PackedStringArray(o.get("ingredients", []))),
            ",".join(PackedStringArray(o.get("timeline", []))),
            str(o.get("ready", false)),
            str(o.get("exec_index", 0)),
            # Idem côté adverse : son plat évolue, et hand_count est la seule
            # information de main que `_public_view` laisse passer.
            JSON.stringify(o.get("dish", {})),
            str(o.get("hand_count", 0)),
        ])
    return "|".join(PackedStringArray(parts))
```

- [ ] **Step 4: Vérifier que les tests de signature passent**

Run : `godot --headless --import` puis
`godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gtest=res://tests/test_view_signature.gd -gexit`
Expected : PASS (6 tests).

- [ ] **Step 5: Écrire les tests du `PlanningPresenter`**

Créer `tests/test_planning_presenter.gd` :

```gdscript
extends GutTest

var _db: ContentDB

func before_all():
    _db = MatchContent.db()

func _state() -> GameState:
    return GameCore.start_match(_db, _db.match_config, 42, ["p0", "p1"])

func _view_of(state: GameState) -> Dictionary:
    return GameCore.get_view(_db, state, "p0")

func test_budget_text_affiche_le_budget_restant():
    assert_eq(PlanningPresenter.budget_text(_view_of(_state())), "Budget restant : 10")

func test_catalogue_marque_abordable_selon_le_budget():
    var state := _state()
    state.players["p0"].budget_left = 2
    var rows := PlanningPresenter.ingredient_catalog(_db, _view_of(state))
    var by_id: Dictionary = {}
    for r in rows:
        by_id[r["id"]] = r
    assert_true(by_id["tomate"]["affordable"], "tomate coûte 2, budget 2 → abordable")
    assert_false(by_id["boeuf"]["affordable"], "boeuf coûte 3, budget 2 → hors budget")
    assert_eq(String(by_id["boeuf"]["name"]), "Bœuf", "on affiche display_name")

func test_catalogue_bloque_tout_a_la_limite_d_ingredients():
    var state := _state()
    state.players["p0"].ingredients = ["tomate", "tomate", "tomate", "tomate", "tomate", "tomate"]
    var rows := PlanningPresenter.ingredient_catalog(_db, _view_of(state))
    for r in rows:
        assert_false(r["affordable"], "limite de 6 ingrédients atteinte")

func test_ingredients_choisis_portent_leur_index():
    var state := _state()
    GameCore.apply_intent(_db, state, "p0", {"type": Intents.ADD_INGREDIENT, "ingredient_id": "tomate"})
    GameCore.apply_intent(_db, state, "p0", {"type": Intents.ADD_INGREDIENT, "ingredient_id": "citron"})
    var rows := PlanningPresenter.chosen_ingredients(_db, _view_of(state))
    assert_eq(rows.size(), 2)
    assert_eq(int(rows[1]["index"]), 1)
    assert_eq(String(rows[1]["name"]), "Citron")

func test_catalogue_d_actions_bloque_a_la_limite_de_timeline():
    var state := _state()
    state.players["p0"].timeline = ["cuire", "cuire", "cuire", "cuire", "cuire", "cuire"]
    var rows := PlanningPresenter.action_catalog(_db, _view_of(state))
    for r in rows:
        assert_false(r["addable"], "limite de 6 actions atteinte")

func test_timeline_rows_est_ordonnee_avec_index():
    var state := _state()
    GameCore.apply_intent(_db, state, "p0", {"type": Intents.ADD_ACTION, "action_id": "cuire"})
    GameCore.apply_intent(_db, state, "p0", {"type": Intents.ADD_ACTION, "action_id": "mixer"})
    var rows := PlanningPresenter.timeline_rows(_db, _view_of(state))
    assert_eq(rows.size(), 2)
    assert_eq(String(rows[0]["name"]), "Cuire")
    assert_eq(int(rows[1]["index"]), 1)

func test_dish_rows_couvre_toutes_les_stats():
    var rows := PlanningPresenter.dish_rows(_view_of(_state()))
    assert_eq(rows.size(), Stats.KEYS.size())

func test_hand_rows_utilise_le_nom_affichable_et_la_jouabilite():
    var state := _state()
    state.players["p0"].hand = ["card_boost_umami", "card_saboter"]
    var rows := PlanningPresenter.hand_rows(_db, _view_of(state))
    var by_id: Dictionary = {}
    for r in rows:
        by_id[r["card_id"]] = r
    assert_eq(String(by_id["card_boost_umami"]["name"]), "Umami+")
    assert_true(by_id["card_boost_umami"]["playable"], "carte globale jouable en planning")
    assert_false(by_id["card_saboter"]["playable"], "carte contextuelle injouable en planning")
    assert_ne(String(by_id["card_saboter"]["reason"]), "", "un motif est fourni")

func test_ready_button_text_bascule():
    var state := _state()
    assert_eq(PlanningPresenter.ready_button_text(_view_of(state)), "Je suis prêt")
    state.players["p0"].ready = true
    assert_eq(PlanningPresenter.ready_button_text(_view_of(state)), "Annuler prêt")

func test_constructeurs_d_intentions():
    assert_eq(PlanningPresenter.add_ingredient("tomate"),
        {"type": Intents.ADD_INGREDIENT, "ingredient_id": "tomate"})
    assert_eq(PlanningPresenter.remove_ingredient(2),
        {"type": Intents.REMOVE_INGREDIENT, "index": 2})
    assert_eq(PlanningPresenter.add_action("cuire"),
        {"type": Intents.ADD_ACTION, "action_id": "cuire"})
    assert_eq(PlanningPresenter.remove_action(0),
        {"type": Intents.REMOVE_ACTION, "index": 0})
    assert_eq(PlanningPresenter.play_card("card_saboter"),
        {"type": Intents.PLAY_CARD, "card_id": "card_saboter"})

func test_toggle_ready_inverse_l_etat_courant():
    var state := _state()
    assert_eq(PlanningPresenter.toggle_ready(_view_of(state)),
        {"type": Intents.SET_READY, "ready": true})
    state.players["p0"].ready = true
    assert_eq(PlanningPresenter.toggle_ready(_view_of(state)),
        {"type": Intents.SET_READY, "ready": false})
```

- [ ] **Step 6: Lancer pour vérifier l'échec**

Run : `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gtest=res://tests/test_planning_presenter.gd -gexit`
Expected : ÉCHEC — « Identifier "PlanningPresenter" not declared ».

- [ ] **Step 7: Implémenter `PlanningPresenter`**

Créer `presentation/view_models/planning_presenter.gd` :

```gdscript
class_name PlanningPresenter
extends RefCounted

# Pur : (vue, contenu) → lignes affichables, et (saisie) → dict d'Intention.
# Aucun Node, aucun accès à l'état de jeu, aucun accès réseau.
#
# Les bornes de partie ne sont pas dans la vue (get_view rend phase,
# phase_time_left, result, you, opponents) : on les lit dans db.match_config,
# que le client a déjà chargé. Aucune modification de core/ n'est nécessaire.

static func _you(view: Dictionary) -> Dictionary:
    return view.get("you", {})

static func _sorted_ids(d: Dictionary) -> Array:
    var ids: Array = d.keys()
    ids.sort()
    return ids

static func budget_text(view: Dictionary) -> String:
    return "Budget restant : %d" % int(_you(view).get("budget_left", 0))

static func ingredient_catalog(db: ContentDB, view: Dictionary) -> Array:
    var you := _you(view)
    var budget: int = int(you.get("budget_left", 0))
    var chosen: int = (you.get("ingredients", []) as Array).size()
    var room_left: bool = chosen < db.match_config.ingredients_per_player_max
    var rows: Array = []
    for id in _sorted_ids(db.ingredients):
        var ing: IngredientRes = db.ingredients[id]
        rows.append({
            "id": ing.id,
            "name": ing.display_name,
            "cost": ing.cost,
            "affordable": room_left and ing.cost <= budget,
        })
    return rows

static func chosen_ingredients(db: ContentDB, view: Dictionary) -> Array:
    var rows: Array = []
    var ids: Array = _you(view).get("ingredients", [])
    for i in range(ids.size()):
        var ing: IngredientRes = db.ingredients[ids[i]]
        rows.append({"index": i, "id": ing.id, "name": ing.display_name, "cost": ing.cost})
    return rows

static func action_catalog(db: ContentDB, view: Dictionary) -> Array:
    var used: int = (_you(view).get("timeline", []) as Array).size()
    var addable: bool = used < db.match_config.timeline_actions_max
    var rows: Array = []
    for id in _sorted_ids(db.actions):
        var act: ActionRes = db.actions[id]
        rows.append({"id": act.id, "name": act.display_name, "addable": addable})
    return rows

static func timeline_rows(db: ContentDB, view: Dictionary) -> Array:
    var rows: Array = []
    var ids: Array = _you(view).get("timeline", [])
    for i in range(ids.size()):
        var act: ActionRes = db.actions[ids[i]]
        rows.append({"index": i, "id": act.id, "name": act.display_name})
    return rows

static func dish_rows(view: Dictionary) -> Array:
    var dish: Dictionary = _you(view).get("dish", {})
    var rows: Array = []
    for k in Stats.KEYS:
        rows.append({"key": k, "value": int(dish.get(k, 0))})
    return rows

# Rejoue la règle de CardResolver.is_playable à partir de la SEULE vue. La vue est
# déjà relative à son lecteur (you / opponents), ce qui suffit à désigner la cible.
# Duplication assumée, verrouillée par tests/test_card_playability_equivalence.gd.
static func card_playable(view: Dictionary, card: CardRes) -> Dictionary:
    var phase: int = int(view.get("phase", GameState.Phase.PLANNING))
    if card.type == CardRes.Type.GLOBAL:
        if phase == GameState.Phase.PLANNING or phase == GameState.Phase.EXECUTION:
            return {"ok": true, "error": ""}
        return {"ok": false, "error": "carte globale hors phase jouable"}
    if phase != GameState.Phase.EXECUTION:
        return {"ok": false, "error": "carte contextuelle jouable seulement en exécution"}
    var target: Dictionary = _target_of(view, card)
    if String(_current_action(target)) != card.linked_action:
        return {"ok": false, "error": "action liée non en cours sur la cible"}
    return {"ok": true, "error": ""}

static func _target_of(view: Dictionary, card: CardRes) -> Dictionary:
    if card.target == CardRes.Target.SELF:
        return _you(view)
    var opponents: Dictionary = view.get("opponents", {})
    var ids := _sorted_ids(opponents)
    if ids.is_empty():
        return _you(view)
    return opponents[ids[0]]

static func _current_action(player_view: Dictionary) -> String:
    var timeline: Array = player_view.get("timeline", [])
    var idx: int = int(player_view.get("exec_index", 0))
    if idx >= 0 and idx < timeline.size():
        return String(timeline[idx])
    return ""

static func hand_rows(db: ContentDB, view: Dictionary) -> Array:
    var rows: Array = []
    for card_id in _you(view).get("hand", []):
        if not db.cards.has(card_id):
            continue
        var card: CardRes = db.cards[card_id]
        var verdict := card_playable(view, card)
        rows.append({
            "card_id": card.id,
            "name": card.display_name,
            "playable": bool(verdict["ok"]),
            "reason": String(verdict["error"]),
        })
    return rows

static func ready_button_text(view: Dictionary) -> String:
    return "Annuler prêt" if bool(_you(view).get("ready", false)) else "Je suis prêt"

# --- Constructeurs d'Intentions : les scènes ne manipulent aucun littéral ---
static func add_ingredient(id: String) -> Dictionary:
    return {"type": Intents.ADD_INGREDIENT, "ingredient_id": id}

static func remove_ingredient(index: int) -> Dictionary:
    return {"type": Intents.REMOVE_INGREDIENT, "index": index}

static func add_action(id: String) -> Dictionary:
    return {"type": Intents.ADD_ACTION, "action_id": id}

static func remove_action(index: int) -> Dictionary:
    return {"type": Intents.REMOVE_ACTION, "index": index}

static func play_card(card_id: String) -> Dictionary:
    return {"type": Intents.PLAY_CARD, "card_id": card_id}

static func toggle_ready(view: Dictionary) -> Dictionary:
    return {"type": Intents.SET_READY, "ready": not bool(_you(view).get("ready", false))}
```

- [ ] **Step 8: Vérifier que les tests passent**

Run : `godot --headless --import` puis
`godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gtest=res://tests/test_planning_presenter.gd -gexit`
Expected : PASS (11 tests).

- [ ] **Step 9: Suite complète**

Run : `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit`
Expected : « All tests passed! », 302 tests.

- [ ] **Step 10: Commit**

```bash
git add presentation/view_models tests/test_view_signature.gd tests/test_view_signature.gd.uid tests/test_planning_presenter.gd tests/test_planning_presenter.gd.uid
git commit -m "feat(presentation): ViewSignature + PlanningPresenter (logique pure testée)"
```

---

## Task 6 : `planning_screen.gd` — l'écran de planning jouable

**Files:**
- Create: `presentation/scenes/planning_screen.gd`
- Modify: `presentation/scenes/match.gd` (`_screen_for`)

**Interfaces:**
- Consumes: `PlanningPresenter.*` et `ViewSignature.of` (T5) ; l'autoload `MatchSession` (T3) ; la coquille appelle `refresh(view: Dictionary)` sur l'écran.
- Produces: `PlanningScreen` — `class_name PlanningScreen extends Control`, méthode publique `refresh(view: Dictionary) -> void`.

- [ ] **Step 1: Écrire l'écran**

Créer `presentation/scenes/planning_screen.gd` :

```gdscript
class_name PlanningScreen
extends Control

# Câblage seul : aucun nom de champ de vue, aucun littéral d'intent. Tout passe
# par PlanningPresenter.

var _budget: Label
var _catalog: ItemList
var _chosen: ItemList
var _actions: ItemList
var _timeline: ItemList
var _hand: ItemList
var _dish: Label
var _ready_btn: Button
var _rejection: Label

var _last_signature: String = ""
var _view: Dictionary = {}
var _catalog_ids: Array = []
var _action_ids: Array = []
var _hand_ids: Array = []

func _init() -> void:
    size_flags_vertical = Control.SIZE_EXPAND_FILL
    _build()

func _build() -> void:
    var root := VBoxContainer.new()
    root.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(root)

    _budget = Label.new()
    root.add_child(_budget)

    # Critère « Intention refusée par l'hôte = retour visuel » (food-wars-022).
    # C'est un retour de RÈGLE, pas une panne réseau : il appartient à l'écran où
    # le geste a été fait, pas au bandeau réseau de la coquille (T9). Un rejet est
    # un événement ponctuel, absent de la vue — d'où l'écoute de `events_received`
    # plutôt qu'une lecture dans `refresh`.
    # Limitation assumée (§8 de la spec) : le cœur ne nomme pas l'auteur du rejet
    # et `_broadcast` l'envoie aux deux pairs, donc le message peut s'afficher chez
    # l'adversaire. Le corriger demanderait un adressage par destinataire dans
    # `Protocol`.
    _rejection = Label.new()
    root.add_child(_rejection)

    var columns := HBoxContainer.new()
    columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
    root.add_child(columns)

    _catalog = _titled_list(columns, "Ingrédients disponibles")
    _catalog.item_activated.connect(_on_catalog_activated)
    _chosen = _titled_list(columns, "Mon panier (double-clic = retirer)")
    _chosen.item_activated.connect(_on_chosen_activated)
    _actions = _titled_list(columns, "Actions disponibles")
    _actions.item_activated.connect(_on_action_activated)
    _timeline = _titled_list(columns, "Ma timeline (double-clic = retirer)")
    _timeline.item_activated.connect(_on_timeline_activated)
    _hand = _titled_list(columns, "Ma main (double-clic = jouer)")
    _hand.item_activated.connect(_on_hand_activated)

    _dish = Label.new()
    root.add_child(_dish)

    _ready_btn = Button.new()
    _ready_btn.text = "Je suis prêt"
    _ready_btn.pressed.connect(_on_ready_pressed)
    root.add_child(_ready_btn)

func _ready() -> void:
    MatchSession.events_received.connect(_on_events_received)

func _on_events_received(events: Array) -> void:
    for e in events:
        if String(e.get("type", "")) == "intent_rejected":
            _rejection.text = "Action refusée : %s" % String(e.get("reason", ""))
            return

func _titled_list(parent: Control, title: String) -> ItemList:
    var col := VBoxContainer.new()
    col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    col.size_flags_vertical = Control.SIZE_EXPAND_FILL
    var label := Label.new()
    label.text = title
    col.add_child(label)
    var list := ItemList.new()
    list.size_flags_vertical = Control.SIZE_EXPAND_FILL
    col.add_child(list)
    parent.add_child(col)
    return list

func refresh(view: Dictionary) -> void:
    _view = view
    var sig := ViewSignature.of(view)
    if sig == _last_signature:
        return
    _last_signature = sig
    var db := MatchSession.db()

    _budget.text = PlanningPresenter.budget_text(view)
    _ready_btn.text = PlanningPresenter.ready_button_text(view)

    _catalog.clear()
    _catalog_ids.clear()
    for row in PlanningPresenter.ingredient_catalog(db, view):
        var idx := _catalog.add_item("%s (%d)" % [row["name"], row["cost"]])
        _catalog.set_item_disabled(idx, not bool(row["affordable"]))
        _catalog_ids.append(row["id"])

    _chosen.clear()
    for row in PlanningPresenter.chosen_ingredients(db, view):
        _chosen.add_item("%s (%d)" % [row["name"], row["cost"]])

    _actions.clear()
    _action_ids.clear()
    for row in PlanningPresenter.action_catalog(db, view):
        var aidx := _actions.add_item(String(row["name"]))
        _actions.set_item_disabled(aidx, not bool(row["addable"]))
        _action_ids.append(row["id"])

    _timeline.clear()
    for row in PlanningPresenter.timeline_rows(db, view):
        _timeline.add_item("%d. %s" % [int(row["index"]) + 1, row["name"]])

    _hand.clear()
    _hand_ids.clear()
    for row in PlanningPresenter.hand_rows(db, view):
        var hidx := _hand.add_item(String(row["name"]))
        _hand.set_item_disabled(hidx, not bool(row["playable"]))
        if not bool(row["playable"]):
            _hand.set_item_tooltip(hidx, String(row["reason"]))
        _hand_ids.append(row["card_id"])

    var stats: Array = []
    for row in PlanningPresenter.dish_rows(view):
        stats.append("%s %d" % [row["key"], row["value"]])
    _dish.text = "Plat : " + "  ".join(PackedStringArray(stats))

func _on_catalog_activated(index: int) -> void:
    MatchSession.submit(PlanningPresenter.add_ingredient(String(_catalog_ids[index])))

func _on_chosen_activated(index: int) -> void:
    MatchSession.submit(PlanningPresenter.remove_ingredient(index))

func _on_action_activated(index: int) -> void:
    MatchSession.submit(PlanningPresenter.add_action(String(_action_ids[index])))

func _on_timeline_activated(index: int) -> void:
    MatchSession.submit(PlanningPresenter.remove_action(index))

func _on_hand_activated(index: int) -> void:
    MatchSession.submit(PlanningPresenter.play_card(String(_hand_ids[index])))

func _on_ready_pressed() -> void:
    MatchSession.submit(PlanningPresenter.toggle_ready(_view))
```

- [ ] **Step 2: Brancher l'écran dans la coquille**

Dans `presentation/scenes/match.gd`, remplacer `_screen_for` par :

```gdscript
func _screen_for(phase: int) -> Control:
    if phase == GameState.Phase.PLANNING:
        return PlanningScreen.new()
    return null
```

- [ ] **Step 3: Importer et vérifier que la suite reste verte**

Run : `godot --headless --import` puis `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit`
Expected : « All tests passed! », 302 tests (aucun test nouveau — l'écran est du câblage, sa logique est déjà couverte par T5).

- [ ] **Step 4: Vérification manuelle**

Run : `godot`
Attendu :
1. Lobby → « Partie locale » → l'écran de planning s'affiche : budget 10, cinq colonnes remplies.
2. Double-cliquer un ingrédient abordable → il apparaît dans « Mon panier », le budget diminue, la ligne « Plat » change.
3. Dépenser jusqu'à ce que le budget ne couvre plus rien → les entrées trop chères deviennent grisées.
4. Double-cliquer dans « Mon panier » → l'ingrédient repart, le budget remonte.
5. Ajouter des actions → elles apparaissent numérotées dans la timeline ; à 6 actions, le catalogue d'actions se grise.
6. Dans « Ma main », `Umami+` est actif et `Sabotage` grisé (survoler affiche le motif).
7. Cliquer « Je suis prêt » → le bouton devient « Annuler prêt », puis la phase bascule en EXÉCUTION (l'adversaire factice est déjà prêt) et le corps de l'écran redevient vide — attendu jusqu'à T8.
8. **Critère « Intention refusée = retour visuel » de `food-wars-022`.** Provoquer un
   refus : après avoir posé 6 ingrédients (le maximum), forcer un septième ajout en
   double-cliquant une entrée du catalogue restée active — ou, plus sûrement, lancer une
   fois le jeu avec `MatchSession.submit({"type": Intents.ADD_INGREDIENT, "ingredient_id": "inexistant"})`
   appelé depuis `_on_ready_pressed`. Attendu : le label sous le budget affiche
   « Action refusée : … » avec le motif rendu par le cœur. Ce point ne vérifie que le
   RENDU : contrairement à ce que cette étape affirmait, le critère est testable headless
   et l'est désormais (`tests/test_planning_screen.gd`, critère 5) — `GameCore._reject` →
   `NetSession.events_produced` → `MatchSession.events_received` → label sont tous
   synchrones, y compris le cas du double-clic refusé sur une vue en retard.

- [ ] **Step 5: Commit**

```bash
git add presentation/scenes/planning_screen.gd presentation/scenes/planning_screen.gd.uid presentation/scenes/match.gd
git commit -m "feat(presentation): écran de planning jouable (ingrédients, timeline, main)"
```

---

## Task 7 : `ExecutionPresenter`, `JudgmentPresenter` et le test d'équivalence

**Files:**
- Create: `presentation/view_models/execution_presenter.gd`, `presentation/view_models/judgment_presenter.gd`
- Test: `tests/test_execution_presenter.gd`, `tests/test_judgment_presenter.gd`, `tests/test_card_playability_equivalence.gd`

**Interfaces:**
- Consumes: `PlanningPresenter.card_playable(view, card)` et `hand_rows(db, view)` (T5) ; `CardResolver.is_playable(state, caster_id, card)` (cœur, pour l'équivalence).
- Produces:
  - `ExecutionPresenter.timeline_progress(db, view) -> Array` de `{index, name, state}` avec `state` ∈ `"done"` / `"current"` / `"pending"`
  - `ExecutionPresenter.opponent_rows(db, view) -> Array` de `{id, timeline_text, dish_text, ready, hand_count}`
  - `ExecutionPresenter.event_lines(events: Array) -> Array` de `String` — critère « événements aléatoires annoncés à l'écran » de `food-wars-023`
  - `JudgmentPresenter.verdict_lines(view, local_id) -> Array` de `String`
  - `JudgmentPresenter.outcome_text(view, local_id) -> String` (`"VICTOIRE"` / `"DÉFAITE"` / `"ÉGALITÉ"` / `"—"`)
  - `JudgmentPresenter.dish_comparison(view) -> Array` de `{stat, mine, theirs}` — critère « les deux plats révélés ». Pas de `local_id` : la vue est déjà relative à son lecteur (`you` *est* le joueur local)
  - `JudgmentPresenter.score_breakdown(db, view) -> Array` de `{criterion, weight, mine, theirs, mine_points, theirs_points}` — critère « détail du score par critère »

- [ ] **Step 1: Écrire le test d'équivalence de jouabilité**

C'est le garde-fou de la duplication de règle décrite en §7 de la spec. Créer `tests/test_card_playability_equivalence.gd` :

```gdscript
extends GutTest

# La jouabilité d'une carte est recalculée dans PlanningPresenter à partir de la
# seule vue, parce que l'invité n'a pas de GameState. Ce test verrouille
# l'équivalence avec la règle du cœur : si CardResolver change, il casse ici.

var _db: ContentDB

func before_all():
    _db = MatchContent.db()

func _assert_equivalent(state: GameState, card_id: String, label: String) -> void:
    var card: CardRes = _db.cards[card_id]
    var expected := CardResolver.is_playable(state, "p0", card)
    var actual := PlanningPresenter.card_playable(GameCore.get_view(_db, state, "p0"), card)
    assert_eq(bool(actual["ok"]), bool(expected["ok"]),
        "%s : verdict presenter ≠ verdict cœur" % label)

func test_carte_globale_en_planning():
    var state := GameCore.start_match(_db, _db.match_config, 5, ["p0", "p1"])
    _assert_equivalent(state, "card_boost_umami", "globale / planning")

func test_carte_globale_en_jugement():
    var state := GameCore.start_match(_db, _db.match_config, 5, ["p0", "p1"])
    state.phase = GameState.Phase.JUDGMENT
    _assert_equivalent(state, "card_boost_umami", "globale / jugement")

func test_carte_contextuelle_en_planning():
    var state := GameCore.start_match(_db, _db.match_config, 5, ["p0", "p1"])
    _assert_equivalent(state, "card_saboter", "contextuelle / planning")

func test_carte_contextuelle_action_liee_en_cours_chez_la_cible():
    # card_saboter cible l'adversaire et est liée à "cuire".
    var state := GameCore.start_match(_db, _db.match_config, 5, ["p0", "p1"])
    state.phase = GameState.Phase.EXECUTION
    state.players["p1"].timeline = ["cuire", "mixer"]
    state.players["p1"].exec_index = 0
    _assert_equivalent(state, "card_saboter", "contextuelle / action liée en cours")

func test_carte_contextuelle_autre_action_en_cours_chez_la_cible():
    var state := GameCore.start_match(_db, _db.match_config, 5, ["p0", "p1"])
    state.phase = GameState.Phase.EXECUTION
    state.players["p1"].timeline = ["cuire", "mixer"]
    state.players["p1"].exec_index = 1
    _assert_equivalent(state, "card_saboter", "contextuelle / autre action en cours")

func test_carte_contextuelle_timeline_terminee_chez_la_cible():
    var state := GameCore.start_match(_db, _db.match_config, 5, ["p0", "p1"])
    state.phase = GameState.Phase.EXECUTION
    state.players["p1"].timeline = ["cuire"]
    state.players["p1"].exec_index = 1
    _assert_equivalent(state, "card_saboter", "contextuelle / timeline terminée")

func test_carte_globale_en_execution():
    var state := GameCore.start_match(_db, _db.match_config, 5, ["p0", "p1"])
    state.phase = GameState.Phase.EXECUTION
    _assert_equivalent(state, "card_boost_umami", "globale / exécution")

# --- Désignation de la cible ---
#
# Les sept cas ci-dessus ne peuvent PAS départager les deux implémentations : à deux
# joueurs il n'y a qu'un seul adversaire, donc tout choix le désigne. Les deux cas
# suivants existent pour ça.
#
#   CardResolver.target_id       → premier de `state.player_order` qui n'est pas le
#                                  lanceur (core/systems/card_resolver.gd:7)
#   PlanningPresenter._target_of → première clé de `view.opponents`
#
# L'ordre des joueurs est celui de la table, il n'a aucune raison d'être alphabétique.
# On le choisit donc à contre-emploi de l'alphabet : un presenter qui trierait ses clés
# désignerait "aa" là où le cœur désigne "zz".

func test_la_cible_suit_l_ordre_des_joueurs_et_non_l_alphabet():
    var state := GameCore.start_match(_db, _db.match_config, 5, ["p0", "zz", "aa"])
    state.phase = GameState.Phase.EXECUTION
    state.players["zz"].timeline = ["cuire"]
    state.players["zz"].exec_index = 0
    state.players["aa"].timeline = ["mixer"]
    state.players["aa"].exec_index = 0
    assert_true(bool(CardResolver.is_playable(state, "p0", _db.cards["card_saboter"])["ok"]),
        "prémisse : pour le cœur, la cible est zz et son action liée tourne")
    _assert_equivalent(state, "card_saboter", "cible / ordre de table")

func test_la_cible_suit_l_ordre_des_joueurs_meme_quand_l_alphabet_l_avantage():
    # Le symétrique, sans lequel le cas ci-dessus se satisferait d'un presenter qui
    # viserait toujours le DERNIER par ordre alphabétique.
    var state := GameCore.start_match(_db, _db.match_config, 5, ["p0", "zz", "aa"])
    state.phase = GameState.Phase.EXECUTION
    state.players["zz"].timeline = ["mixer"]
    state.players["zz"].exec_index = 0
    state.players["aa"].timeline = ["cuire"]
    state.players["aa"].exec_index = 0
    assert_false(bool(CardResolver.is_playable(state, "p0", _db.cards["card_saboter"])["ok"]),
        "prémisse : la cible du cœur est zz, qui ne cuit pas")
    _assert_equivalent(state, "card_saboter", "cible / alphabet trompeur")

# --- La même équivalence, mais du côté de l'INVITÉ ---
#
# Les cas ci-dessus travaillent sur une vue rendue par get_view, donc celle de l'HÔTE.
# L'invité reçoit du JSON. Un garde qui ne teste que le côté hôte laisserait passer une
# divergence qui ne se produit que sur le fil.

func _guest_view_of(state: GameState, viewer: String) -> Dictionary:
    var msg := Protocol.build_snapshot(GameCore.get_view(_db, state, viewer), 1, 0)
    var restored: Dictionary = Protocol.read_snapshot(Protocol.deserialize(Protocol.serialize(msg)))["view"]
    var r := Reconciler.new()
    r.apply_snapshot(restored, 1, 0)
    return r.current_view()

func test_equivalence_tient_a_travers_le_reseau_en_1v1():
    var state := GameCore.start_match(_db, _db.match_config, 5, ["host", "guest"])
    state.phase = GameState.Phase.EXECUTION
    state.players["host"].timeline = ["cuire"]
    state.players["host"].exec_index = 0
    var card: CardRes = _db.cards["card_saboter"]
    var expected := CardResolver.is_playable(state, "guest", card)
    var actual := PlanningPresenter.card_playable(_guest_view_of(state, "guest"), card)
    assert_eq(bool(actual["ok"]), bool(expected["ok"]),
        "vue reçue par l'invité : verdict presenter ≠ verdict cœur")
    assert_true(bool(expected["ok"]), "prémisse : l'hôte cuit, la carte est jouable")

func test_limite_connue_la_vue_serialisee_perd_l_ordre_des_joueurs():
    # CE TEST DOCUMENTE UN DÉFAUT (food-wars-030), il ne le corrige pas. `JSON.parse`
    # rend les clés triées : l'ordre de la table est détruit sur le fil, donc à trois
    # joueurs la vue de l'invité ne permet plus de désigner la cible du cœur. Quand
    # food-wars-030 sera fait, ce test échouera — il faudra le supprimer.
    var state := GameCore.start_match(_db, _db.match_config, 5, ["p0", "zz", "aa"])
    var local_order: Array = (GameCore.get_view(_db, state, "p0")["opponents"] as Dictionary).keys()
    var guest_order: Array = (_guest_view_of(state, "p0")["opponents"] as Dictionary).keys()
    assert_eq(local_order, ["zz", "aa"], "chez l'hôte, l'ordre est celui de la table")
    assert_eq(guest_order, ["aa", "zz"], "sur le fil, JSON le remplace par l'ordre alphabétique")
    assert_ne(guest_order, local_order,
        "tant que ce test passe, la cible n'est pas dérivable de la vue de l'invité")
```

- [ ] **Step 2: Lancer le test d'équivalence**

Run : `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gtest=res://tests/test_card_playability_equivalence.gd -gexit`
Expected : ÉCHEC sur les deux derniers cas (7 verts / 2 rouges). `PlanningPresenter.card_playable` existe depuis T5, mais son `_target_of` trie les adversaires par ordre alphabétique alors que `CardResolver.target_id` suit `state.player_order` — divergence relevée en revue de `food-wars-022`, invisible à deux joueurs. Corriger `_target_of` pour prendre `opponents.keys()[0]` **sans tri** (`get_view` construit `opponents` dans l'ordre de `player_order`, et les dictionnaires Godot conservent l'ordre d'insertion). Règle générale : quand ce fichier échoue, c'est le presenter qui a tort, jamais le cœur.

- [ ] **Step 3: Écrire les tests des deux presenters**

Créer `tests/test_execution_presenter.gd` :

```gdscript
extends GutTest

var _db: ContentDB

func before_all():
    _db = MatchContent.db()

func _state_in_execution() -> GameState:
    var state := GameCore.start_match(_db, _db.match_config, 11, ["p0", "p1"])
    state.phase = GameState.Phase.EXECUTION
    state.players["p0"].timeline = ["cuire", "mixer", "assaisonner"]
    state.players["p0"].exec_index = 1
    state.players["p1"].timeline = ["mixer"]
    state.players["p1"].exec_index = 0
    return state

func test_progression_marque_fait_courant_et_a_venir():
    var view := GameCore.get_view(_db, _state_in_execution(), "p0")
    var rows := ExecutionPresenter.timeline_progress(_db, view)
    assert_eq(rows.size(), 3)
    assert_eq(String(rows[0]["state"]), "done")
    assert_eq(String(rows[1]["state"]), "current")
    assert_eq(String(rows[2]["state"]), "pending")
    assert_eq(String(rows[1]["name"]), "Mixer")

func test_opponent_rows_n_expose_jamais_la_main_adverse():
    var view := GameCore.get_view(_db, _state_in_execution(), "p0")
    var rows := ExecutionPresenter.opponent_rows(_db, view)
    assert_eq(rows.size(), 1)
    assert_eq(String(rows[0]["id"]), "p1")
    assert_true(rows[0].has("hand_count"), "seul le nombre de cartes est connu")
    assert_false(rows[0].has("hand"), "la main adverse ne doit jamais remonter")
    assert_string_contains(String(rows[0]["timeline_text"]), "Mixer")

func test_event_lines_annonce_les_evenements_aleatoires():
    # Forme réelle produite par EventScheduler : {type, event_id, description}.
    var events := [
        {"type": "event_fired", "event_id": "ev_panne", "description": "Panne de four"},
        {"type": "card_played", "card_id": "card_saboter"},
    ]
    var lines := ExecutionPresenter.event_lines(events)
    assert_eq(lines.size(), 1, "seuls les événements du hasard sont annoncés")
    assert_string_contains(lines[0], "Panne de four")

func test_event_lines_sur_liste_vide():
    assert_eq(ExecutionPresenter.event_lines([]).size(), 0)
```

Créer `tests/test_judgment_presenter.gd` :

```gdscript
extends GutTest

var _db: ContentDB

func before_all():
    _db = MatchContent.db()

func _judged(winner: String) -> Dictionary:
    var state := GameCore.start_match(_db, _db.match_config, 13, ["p0", "p1"])
    # Deux plats NON NULS, et différents l'un de l'autre. Sans ingrédients toutes
    # les stats valent 0 : le test de somme du détail par critère passerait quelle
    # que soit la pondération lue (0 × n'importe quoi = 0), et la comparaison des
    # deux plats ne prouverait pas qu'on lit bien les deux.
    state.players["p0"].ingredients = ["boeuf", "tomate"]   # umami 8, gras 3, acide 4
    state.players["p1"].ingredients = ["sucre"]             # sucre 6, umami 0, gras 0
    state.phase = GameState.Phase.JUDGMENT
    state.result = {"scores": {"p0": 12.0, "p1": 7.0}, "winner": winner}
    return GameCore.get_view(_db, state, "p0")

func test_victoire_du_joueur_local():
    assert_eq(JudgmentPresenter.outcome_text(_judged("p0"), "p0"), "VICTOIRE")

func test_defaite_du_joueur_local():
    assert_eq(JudgmentPresenter.outcome_text(_judged("p1"), "p0"), "DÉFAITE")

func test_egalite():
    assert_eq(JudgmentPresenter.outcome_text(_judged(""), "p0"), "ÉGALITÉ")

func test_sans_resultat_encore():
    var state := GameCore.start_match(_db, _db.match_config, 13, ["p0", "p1"])
    assert_eq(JudgmentPresenter.outcome_text(GameCore.get_view(_db, state, "p0"), "p0"), "—")

func test_lignes_de_verdict_distinguent_vous_et_l_adversaire():
    var lines := JudgmentPresenter.verdict_lines(_judged("p0"), "p0")
    assert_eq(lines.size(), 2)
    assert_string_contains(lines[0], "Vous")
    assert_string_contains(lines[1], "p1")

func test_dish_comparison_revele_les_deux_plats():
    var rows := JudgmentPresenter.dish_comparison(_judged("p0"))
    assert_eq(rows.size(), Stats.KEYS.size(), "une ligne par statistique")
    assert_eq(String(rows[0]["stat"]), String(Stats.KEYS[0]))
    for r in rows:
        assert_true(r.has("mine") and r.has("theirs"),
            "les deux plats sont révélés, pas seulement le mien")
    var by_stat: Dictionary = {}
    for r in rows:
        by_stat[String(r["stat"])] = r
    # Deux plats distincts : la colonne « adversaire » vient bien de opponents[].dish
    # et n'est pas une copie du mien.
    assert_eq(int(by_stat["umami"]["mine"]), 8, "bœuf 5 + tomate 3")
    assert_eq(int(by_stat["umami"]["theirs"]), 0, "le sucre n'apporte pas d'umami")
    assert_eq(int(by_stat["sucre"]["theirs"]), 6, "le plat adverse est bien lu")

func test_score_breakdown_redonne_le_score_du_coeur():
    # Le garde-fou de la duplication : la somme des points par critère doit égaler
    # ce que JudgmentEngine.score_dish calcule sur le même plat. Si la pondération
    # change dans le cœur, ce test le voit.
    var view := _judged("p0")
    var rows := JudgmentPresenter.score_breakdown(_db, view)
    assert_gt(rows.size(), 0, "la fixture définit au moins un critère")
    var total := 0.0
    for r in rows:
        total += float(r["mine_points"])
    var mine: Dictionary = (view["you"] as Dictionary)["dish"]
    assert_gt(total, 0.0, "plat non nul : sans ça la somme serait vraie trivialement")
    assert_almost_eq(total, JudgmentEngine.score_dish(mine, _db.criteria.values()), 0.001,
        "le détail par critère doit sommer au score du cœur")

func test_le_joueur_local_est_toujours_en_premiere_ligne():
    # Identifiants réels du jeu : "dummy" < "local" alphabétiquement, donc un simple
    # tri placerait le joueur local en second. `verdict_lines` ne lit que
    # `result.scores` : la vue peut être construite à la main, sans GameState.
    var view := {"result": {"scores": {"dummy": 3.0, "local": 5.0}, "winner": "local"}}
    var lines := JudgmentPresenter.verdict_lines(view, "local")
    assert_eq(lines.size(), 2)
    assert_string_contains(lines[0], "Vous")
    assert_string_contains(lines[1], "dummy")
```

- [ ] **Step 4: Lancer pour vérifier l'échec**

Run : `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gtest=res://tests/test_execution_presenter.gd -gexit`
Expected : ÉCHEC — « Identifier "ExecutionPresenter" not declared ».

- [ ] **Step 5: Implémenter `ExecutionPresenter`**

Créer `presentation/view_models/execution_presenter.gd` :

```gdscript
class_name ExecutionPresenter
extends RefCounted

# La vue publique d'un adversaire contient ingredients, timeline, ready, exec_index,
# dish, hand_count, deck_count — jamais sa main. L'anti-triche est porté par le cœur,
# dans get_view : la présentation n'a rien à filtrer.
# (Ne pas nommer ici le type du moteur : le grep de frontière de T9 remonterait ce
# fichier en plus de match_session.gd, sur une simple mention en commentaire.)

static func timeline_progress(db: ContentDB, view: Dictionary) -> Array:
    var you: Dictionary = view.get("you", {})
    var ids: Array = you.get("timeline", [])
    var cursor: int = int(you.get("exec_index", 0))
    var rows: Array = []
    for i in range(ids.size()):
        var act: ActionRes = db.actions[ids[i]]
        var status := "pending"
        if i < cursor:
            status = "done"
        elif i == cursor:
            status = "current"
        rows.append({"index": i, "name": act.display_name, "state": status})
    return rows

static func opponent_rows(db: ContentDB, view: Dictionary) -> Array:
    var opponents: Dictionary = view.get("opponents", {})
    var ids: Array = opponents.keys()
    ids.sort()
    var rows: Array = []
    for id in ids:
        var o: Dictionary = opponents[id]
        rows.append({
            "id": String(id),
            "timeline_text": _action_names(db, o.get("timeline", []), int(o.get("exec_index", 0))),
            "dish_text": _dish_text(o.get("dish", {})),
            "ready": bool(o.get("ready", false)),
            "hand_count": int(o.get("hand_count", 0)),
        })
    return rows

static func _action_names(db: ContentDB, ids: Array, cursor: int) -> String:
    var parts: Array = []
    for i in range(ids.size()):
        var act: ActionRes = db.actions[ids[i]]
        if i == cursor:
            parts.append("[%s]" % act.display_name)
        else:
            parts.append(act.display_name)
    return " → ".join(PackedStringArray(parts))

static func _dish_text(dish: Dictionary) -> String:
    var parts: Array = []
    for k in Stats.KEYS:
        parts.append("%s %d" % [k, int(dish.get(k, 0))])
    return "  ".join(PackedStringArray(parts))

# Critère « événements aléatoires annoncés à l'écran » (food-wars-023).
# EventScheduler produit {"type": "event_fired", "event_id", "description"} ;
# `description` porte déjà le display_name lisible, aucune traduction à faire.
# Les autres types d'événements sont ignorés : l'écran d'exécution n'annonce que
# ce qui tombe du hasard, pas les coups joués.
static func event_lines(events: Array) -> Array:
    var lines: Array = []
    for e in events:
        if String(e.get("type", "")) == "event_fired":
            lines.append("⚡ %s" % String(e.get("description", e.get("event_id", ""))))
    return lines
```

- [ ] **Step 6: Implémenter `JudgmentPresenter`**

Créer `presentation/view_models/judgment_presenter.gd` :

```gdscript
class_name JudgmentPresenter
extends RefCounted

# La vue ne porte pas l'identité de son lecteur (you / opponents sont relatifs) :
# le local_id vient de MatchSession.local_id().

static func outcome_text(view: Dictionary, local_id: String) -> String:
    var result: Dictionary = view.get("result", {})
    if result.is_empty() or not result.has("winner"):
        return "—"
    var winner := String(result.get("winner", ""))
    if winner == "":
        return "ÉGALITÉ"
    return "VICTOIRE" if winner == local_id else "DÉFAITE"

static func verdict_lines(view: Dictionary, local_id: String) -> Array:
    var result: Dictionary = view.get("result", {})
    var scores: Dictionary = result.get("scores", {})
    var ids: Array = scores.keys()
    ids.sort()
    # Le tri alphabétique seul ne suffit pas : avec les identifiants réels du jeu
    # ("dummy" < "local" en mode local, "guest" < "host" en relais côté hôte), le
    # joueur local se retrouverait en seconde ligne. On le remonte explicitement.
    if ids.has(local_id):
        ids.erase(local_id)
        ids.push_front(local_id)
    var lines: Array = []
    for id in ids:
        var who := "Vous" if String(id) == local_id else String(id)
        lines.append("%s : %.1f" % [who, float(scores[id])])
    return lines

# Critère « les deux plats révélés en phase de jugement » (food-wars-023).
# En JUDGMENT la vue porte you.dish ET opponents[].dish : la révélation ne demande
# aucune levée de filtre, `_public_view` laissait déjà passer le plat.
static func dish_comparison(view: Dictionary) -> Array:
    var mine: Dictionary = (view.get("you", {}) as Dictionary).get("dish", {})
    var theirs: Dictionary = _opponent_dish(view)
    var rows: Array = []
    for k in Stats.KEYS:
        rows.append({
            "stat": String(k),
            "mine": int(mine.get(k, 0)),
            "theirs": int(theirs.get(k, 0)),
        })
    return rows

# Critère « détail du score par critère » (food-wars-023).
# JudgmentEngine.score_dish somme dish[c.id] * c.weight sur db.criteria ; on refait
# la même somme terme à terme. Aucune modification de core/ : la vue porte les deux
# plats, et les pondérations vivent dans le contenu que le client a déjà chargé.
static func score_breakdown(db: ContentDB, view: Dictionary) -> Array:
    var mine: Dictionary = (view.get("you", {}) as Dictionary).get("dish", {})
    var theirs: Dictionary = _opponent_dish(view)
    var ids: Array = db.criteria.keys()
    ids.sort()
    var rows: Array = []
    for cid in ids:
        var c: CriterionRes = db.criteria[cid]
        var m: int = int(mine.get(c.id, 0))
        var t: int = int(theirs.get(c.id, 0))
        rows.append({
            "criterion": c.id,
            "weight": c.weight,
            "mine": m,
            "theirs": t,
            "mine_points": float(m) * c.weight,
            "theirs_points": float(t) * c.weight,
        })
    return rows

# 1v1 : `opponents` n'a qu'une entrée. On trie pour rester déterministe si un jour
# il y en a plusieurs, plutôt que de dépendre de l'ordre des clés.
static func _opponent_dish(view: Dictionary) -> Dictionary:
    var opponents: Dictionary = view.get("opponents", {})
    var ids: Array = opponents.keys()
    if ids.is_empty():
        return {}
    ids.sort()
    return (opponents[ids[0]] as Dictionary).get("dish", {})
```

- [ ] **Step 7: Vérifier que tout passe**

Run : `godot --headless --import` puis
`godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit`
Expected : « All tests passed! », 325 tests.

- [ ] **Step 8: Commit**

```bash
git add presentation/view_models/execution_presenter.gd presentation/view_models/execution_presenter.gd.uid presentation/view_models/judgment_presenter.gd presentation/view_models/judgment_presenter.gd.uid tests/test_execution_presenter.gd tests/test_execution_presenter.gd.uid tests/test_judgment_presenter.gd tests/test_judgment_presenter.gd.uid tests/test_card_playability_equivalence.gd tests/test_card_playability_equivalence.gd.uid
git commit -m "feat(presentation): presenters exécution/jugement + test d'équivalence de jouabilité"
```

---

## Task 8 : Écrans d'exécution et de jugement

**Files:**
- Create: `presentation/scenes/execution_screen.gd`, `presentation/scenes/judgment_screen.gd`
- Modify: `presentation/scenes/match.gd` (`_screen_for`)

**Interfaces:**
- Consumes: `ExecutionPresenter.*`, `JudgmentPresenter.*` (T7), `PlanningPresenter.hand_rows` / `play_card` (T5), `ViewSignature.of` (T5), l'autoload `MatchSession`.
- Produces: `class_name ExecutionScreen extends Control` et `class_name JudgmentScreen extends Control`, toutes deux avec `refresh(view: Dictionary) -> void`.

- [ ] **Step 1: Écrire `execution_screen.gd`**

Créer `presentation/scenes/execution_screen.gd` :

```gdscript
class_name ExecutionScreen
extends Control

# En exécution, le seul geste autorisé par le cœur est PLAY_CARD.

var _progress: ItemList
var _hand: ItemList
var _opponent: Label
var _events: ItemList
var _last_signature: String = ""
var _hand_ids: Array = []

func _init() -> void:
    size_flags_vertical = Control.SIZE_EXPAND_FILL
    _build()

func _build() -> void:
    var root := VBoxContainer.new()
    root.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(root)

    var columns := HBoxContainer.new()
    columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
    root.add_child(columns)

    var left := VBoxContainer.new()
    left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var l1 := Label.new()
    l1.text = "Ma timeline"
    left.add_child(l1)
    _progress = ItemList.new()
    _progress.size_flags_vertical = Control.SIZE_EXPAND_FILL
    left.add_child(_progress)
    columns.add_child(left)

    var right := VBoxContainer.new()
    right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var l2 := Label.new()
    l2.text = "Ma main (double-clic = jouer)"
    right.add_child(l2)
    _hand = ItemList.new()
    _hand.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _hand.item_activated.connect(_on_hand_activated)
    right.add_child(_hand)
    columns.add_child(right)

    _opponent = Label.new()
    root.add_child(_opponent)

    # Critère « événements aléatoires annoncés à l'écran » (food-wars-023).
    # Journal alimenté par le signal `events_received`, PAS par `refresh` : un
    # événement est un fait ponctuel, il n'apparaît pas dans la vue. Si on ne
    # l'attrapait pas au passage, il serait perdu.
    var l3 := Label.new()
    l3.text = "Événements"
    root.add_child(l3)
    _events = ItemList.new()
    _events.custom_minimum_size = Vector2(0, 90)
    root.add_child(_events)

func _ready() -> void:
    MatchSession.events_received.connect(_on_events_received)

func _on_events_received(events: Array) -> void:
    for line in ExecutionPresenter.event_lines(events):
        _events.add_item(line)
        _events.ensure_current_is_visible()

func refresh(view: Dictionary) -> void:
    var sig := ViewSignature.of(view)
    if sig == _last_signature:
        return
    _last_signature = sig
    var db := MatchSession.db()

    _progress.clear()
    for row in ExecutionPresenter.timeline_progress(db, view):
        var marker := "…"
        if String(row["state"]) == "done":
            marker = "✔"
        elif String(row["state"]) == "current":
            marker = "▶"
        _progress.add_item("%s %s" % [marker, row["name"]])

    _hand.clear()
    _hand_ids.clear()
    for row in PlanningPresenter.hand_rows(db, view):
        var idx := _hand.add_item(String(row["name"]))
        _hand.set_item_disabled(idx, not bool(row["playable"]))
        if not bool(row["playable"]):
            _hand.set_item_tooltip(idx, String(row["reason"]))
        _hand_ids.append(row["card_id"])

    var lines: Array = []
    for row in ExecutionPresenter.opponent_rows(db, view):
        lines.append("%s — %s | main : %d | plat : %s" % [
            row["id"], row["timeline_text"], int(row["hand_count"]), row["dish_text"],
        ])
    _opponent.text = "\n".join(PackedStringArray(lines))

func _on_hand_activated(index: int) -> void:
    MatchSession.submit(PlanningPresenter.play_card(String(_hand_ids[index])))
```

- [ ] **Step 2: Écrire `judgment_screen.gd`**

Créer `presentation/scenes/judgment_screen.gd` :

```gdscript
class_name JudgmentScreen
extends Control

const LOBBY_SCENE := "res://presentation/scenes/lobby.tscn"

var _outcome: Label
var _lines: Label
var _dishes: ItemList
var _breakdown: ItemList
var _last_signature: String = ""

func _init() -> void:
    size_flags_vertical = Control.SIZE_EXPAND_FILL
    _build()

func _build() -> void:
    var root := VBoxContainer.new()
    root.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(root)
    _outcome = Label.new()
    _outcome.text = "—"
    root.add_child(_outcome)
    _lines = Label.new()
    root.add_child(_lines)

    # Critère « les deux plats révélés en phase de jugement » (food-wars-023).
    var l1 := Label.new()
    l1.text = "Les deux plats"
    root.add_child(l1)
    _dishes = ItemList.new()
    _dishes.size_flags_vertical = Control.SIZE_EXPAND_FILL
    root.add_child(_dishes)

    # Critère « détail du score par critère » (food-wars-023).
    var l2 := Label.new()
    l2.text = "Détail du score"
    root.add_child(l2)
    _breakdown = ItemList.new()
    _breakdown.size_flags_vertical = Control.SIZE_EXPAND_FILL
    root.add_child(_breakdown)

    # Critère « retour au menu / rejouer depuis l'écran de fin » (food-wars-023).
    # Il vit ici, sur l'écran de fin, et non sur le bouton générique « Quitter »
    # de la coquille ajouté en T9 : celui-là sert à abandonner en cours de partie.
    var back := Button.new()
    back.text = "Retour au menu"
    back.pressed.connect(_on_back_pressed)
    root.add_child(back)

func refresh(view: Dictionary) -> void:
    var sig := ViewSignature.of(view)
    if sig == _last_signature:
        return
    _last_signature = sig
    var me := MatchSession.local_id()
    var db := MatchSession.db()
    _outcome.text = JudgmentPresenter.outcome_text(view, me)
    _lines.text = "\n".join(PackedStringArray(JudgmentPresenter.verdict_lines(view, me)))

    _dishes.clear()
    for row in JudgmentPresenter.dish_comparison(view):
        _dishes.add_item("%s — moi %d / adversaire %d" % [
            row["stat"], int(row["mine"]), int(row["theirs"]),
        ])

    _breakdown.clear()
    for row in JudgmentPresenter.score_breakdown(db, view):
        _breakdown.add_item("%s (×%.1f) — moi %.1f / adversaire %.1f" % [
            row["criterion"], float(row["weight"]),
            float(row["mine_points"]), float(row["theirs_points"]),
        ])

func _on_back_pressed() -> void:
    MatchSession.leave()
    get_tree().change_scene_to_file(LOBBY_SCENE)
```

- [ ] **Step 3: Aiguiller les trois phases dans la coquille**

Dans `presentation/scenes/match.gd`, remplacer `_screen_for` par :

```gdscript
func _screen_for(phase: int) -> Control:
    match phase:
        GameState.Phase.PLANNING:
            return PlanningScreen.new()
        GameState.Phase.EXECUTION:
            return ExecutionScreen.new()
        GameState.Phase.JUDGMENT, GameState.Phase.FINISHED:
            return JudgmentScreen.new()
        _:
            return null
```

- [ ] **Step 4: Importer et vérifier que la suite reste verte**

Run : `godot --headless --import` puis `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit`
Expected : « All tests passed! », 325 tests.

- [ ] **Step 5: Vérification manuelle**

Run : `godot`
Attendu :
1. Partie locale → planning → composer un plat (≥ 1 ingrédient, ≥ 2 actions) → « Je suis prêt ».
2. L'écran d'exécution s'affiche : la timeline se coche progressivement (`✔` / `▶` / `…`), la ligne adversaire montre sa progression entre crochets et son nombre de cartes en main — **jamais** l'identité de ses cartes.
3. Quand une carte contextuelle devient jouable (action liée en cours chez la cible), elle se dé-grise. La jouer modifie le plat affiché au tour suivant.
4. Fin de l'exécution → écran de jugement : `VICTOIRE` / `DÉFAITE` / `ÉGALITÉ` et les deux scores.
5. L'en-tête passe à `TERMINÉ` et l'écran de jugement reste affiché.

Les quatre points suivants sont les **seuls** qui vérifient quatre critères
d'acceptation de `food-wars-023`. Les presenters sont couverts sous GUT, mais un
presenter juste dont personne n'affiche le résultat laisse le critère non satisfait :

6. **« Événements aléatoires annoncés à l'écran ».** Pendant l'exécution, la liste
   « Événements » se remplit d'au moins une ligne `⚡ …` (la fixture déclenche
   `Coupure de courant`). Si elle reste vide sur toute une exécution, relancer :
   le tirage est aléatoire. Vide sur trois parties = le câblage de `events_received`
   est cassé.
7. **« Les deux plats révélés en phase de jugement ».** La liste « Les deux plats »
   montre six lignes, une par statistique, avec **deux** valeurs chacune (moi /
   adversaire) — et elles diffèrent si les plats diffèrent.
8. **« Détail du score par critère ».** La liste « Détail du score » montre une ligne
   par critère avec son poids. Vérifier à la main que la somme des points « moi »
   égale le score affiché en haut : c'est ce que le test d'équivalence garantit sous
   GUT, ce point confirme que c'est bien ce qui est affiché.
9. **« Retour au menu / rejouer depuis l'écran de fin ».** Le bouton « Retour au
   menu » de l'écran de jugement ramène au lobby, et relancer « Partie locale »
   démarre une partie neuve (budget plein, panier vide). À ne pas confondre avec
   « Quitter la partie » de la coquille, ajouté en T9.

- [ ] **Step 6: Commit**

```bash
git add presentation/scenes/execution_screen.gd presentation/scenes/execution_screen.gd.uid presentation/scenes/judgment_screen.gd presentation/scenes/judgment_screen.gd.uid presentation/scenes/match.gd
git commit -m "feat(presentation): écrans d'exécution et de jugement"
```

---

## Task 9 : Pannes réseau, retour au lobby, checklist manuelle

Ticket `food-wars-024` : la partie est jouable de bout en bout, y compris quand le réseau lâche.

**Files:**
- Modify: `presentation/scenes/match.gd` (bandeau, écran de fin, bouton de retour)
- Modify: `presentation/scenes/lobby.gd` (centrage du bloc — relevé de revue de 021)
- Modify: `presentation/match_session.gd` (table rase à l'ouverture d'un socket, fermeture du transport — relevés de revue de 021)
- Modify: `net/i_transport.gd`, `net/in_memory_transport.gd`, `net/websocket_transport.gd` (`close()`, envoi refusé sur socket non ouvert)
- Modify: `docs/MANUAL-E2E.md`
- Create: `tests/test_end_to_end_match.gd` (fichier de VÉRIFICATION, à inscrire dans `VERIFICATION_TEST_FILES`)

**Interfaces:**
- Consumes: signaux `session_paused` / `session_resumed` / `session_ended` de `MatchSession` (T3). **Pas** `events_received` : il est consommé par les écrans de planning (T6) et d'exécution (T8).
- Produces: rien de consommé par une tâche ultérieure.

- [ ] **Step 1: Bandeau d'état et retour au lobby dans la coquille**

Dans `presentation/scenes/match.gd`, compléter `_ready` et `_build`, et ajouter les gestionnaires :

```gdscript
func _ready() -> void:
    _build()
    MatchSession.view_updated.connect(_on_view_updated)
    MatchSession.session_paused.connect(_on_session_paused)
    MatchSession.session_resumed.connect(_on_session_resumed)
    MatchSession.session_ended.connect(_on_session_ended)
```

La coquille n'écoute **pas** `events_received` : les rejets d'Intention sont
affichés par l'écran de planning (T6) et les événements aléatoires par l'écran
d'exécution (T7/T8). Le bandeau de la coquille ne porte que l'état du **lien
réseau** — pause, reprise, fin de session. Mélanger les deux ferait clignoter une
règle de jeu dans un bandeau de panne.

Dans `_build`, après l'ajout de `_slot`, ajouter le bouton de sortie :

```gdscript
    var quit_btn := Button.new()
    quit_btn.text = "Quitter la partie"
    quit_btn.pressed.connect(_on_quit_pressed)
    box.add_child(quit_btn)
```

Puis, à la fin du fichier :

```gdscript
func _on_session_paused(peer_id: String) -> void:
    _banner.text = "%s s'est déconnecté — 30 s pour revenir…" % peer_id

func _on_session_resumed(peer_id: String) -> void:
    _banner.text = "%s est de retour." % peer_id

func _on_session_ended(reason: String) -> void:
    _banner.text = "Partie interrompue : %s" % reason

func _on_quit_pressed() -> void:
    MatchSession.leave()
    get_tree().change_scene_to_file(LOBBY_SCENE)
```

**Un bandeau ne suffit pas au critère 3 du ticket**, qui demande un *écran de fin
explicite*. `MatchSession._process()` continue d'émettre `view_updated` après la fin
de session : un bandeau seul flotterait au-dessus d'un écran de phase encore vivant,
et serait remplacé à la frame suivante. `_on_session_ended` pose donc un état, pas
un message — `_ended = true`, que `_on_view_updated` teste en tête pour rendre la
main —, et échange le contenu du `_slot` contre un écran de fin qui nomme la cause
en clair (`host_disconnected` → « L'hôte a quitté la partie. », `peer_lost` →
« L'adversaire ne s'est pas reconnecté dans la fenêtre de 30 s. ») et porte un
bouton « Retour au menu ». Le bandeau garde la raison brute : c'est un diagnostic.

L'écran de fin ne répète pas son propre titre : l'en-tête de la coquille affiche déjà
« PARTIE INTERROMPUE ». Observé au rendu, la version avec titre empilait trois fois
la même phrase.

- [ ] **Step 2: Vérifier que la suite reste verte**

Run : `godot --headless --import` puis `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit`
Expected : « All tests passed! », 325 tests.

- [ ] **Step 3: Étendre la checklist manuelle**

Ajouter à la fin de `docs/MANUAL-E2E.md` une section :

Ce qui est couvert automatiquement par `tests/test_end_to_end_match.gd` — le
**câblage** — n'a pas à y figurer. Ce qui reste est ce qu'aucun test headless ne
voit : **le rendu**.

```markdown
## Couche de présentation (Plan 4)

### A. Partie locale (aucun relais requis)

1. `godot` → le lobby s'affiche, **bloc centré** dans la fenêtre, champ relais
   pré-rempli `ws://localhost:8080`.
2. « Partie locale » → écran de planning, budget 10, les cinq colonnes occupent
   la fenêtre.
3. Composer un plat : ingrédients (les trop chers sont **grisés** et ne réagissent
   pas au double-clic), 2-3 actions, puis « Je suis prêt ».
4. Exécution : la timeline se coche (`✔` / `▶` / `…`), la ligne adversaire
   affiche son avancement et son **nombre** de cartes, jamais leur identité.
5. Exécution : la liste « Événements » reçoit au moins une ligne `⚡ …` (tirage
   aléatoire — relancer si besoin, mais vide sur trois parties = câblage cassé).
6. Une Intention refusée par le cœur affiche « Action refusée : … » sous le budget,
   à l'écran de planning.
7. Survoler une carte grisée de « Ma main » : l'**infobulle** donne le motif. Seul
   point de la checklist qui exige un survol.
8. Jugement : VICTOIRE / DÉFAITE / ÉGALITÉ + les deux scores.
9. Jugement : « Les deux plats » liste les six statistiques avec les deux valeurs,
   et « Détail du score » une ligne par critère avec son poids ; la somme des points
   « moi » retombe sur le score affiché.
10. « Retour au menu » (écran de jugement) → lobby, et une nouvelle partie démarre
    propre. Distinct de « Quitter la partie » (coquille), qui abandonne en cours.

### B. Partie en réseau réel (deux instances + relais)

1. `cd relay && npm start` dans un terminal.
2. Instance A : « Créer une room » → un code s'affiche dans le lobby.
3. Instance B : saisir le code → « Rejoindre ». Les deux basculent sur l'écran
   de match.
4. Jouer des deux côtés : chaque geste d'un joueur apparaît chez l'autre au
   snapshot suivant.
5. Vérifier que la main adverse n'est **jamais** visible (seul son nombre de
   cartes l'est).
6. Les deux prêts → l'exécution démarre simultanément des deux côtés.
7. Le jugement affiche le même score des deux côtés, avec VICTOIRE d'un côté et
   DÉFAITE de l'autre.

### C. Pannes réseau

1. En pleine partie, fermer l'instance **invité** → l'hôte affiche
   « guest s'est déconnecté — 30 s pour revenir… » et **garde l'écran de la phase**.
2. Relancer l'invité et rejoindre avec le même code dans la fenêtre → le bandeau
   passe à « guest est de retour. » et l'invité retrouve l'état courant (resync).
3. Laisser expirer les 30 s → bascule sur l'**écran de fin** : « PARTIE INTERROMPUE »,
   cause en clair, bouton « Retour au menu ». L'écran de phase a disparu.
4. Fermer l'instance **hôte** → l'invité bascule sur le même écran de fin, cause
   « L'hôte a quitté la partie. » (terminale, conforme au Plan 3-bis).
5. Depuis cet écran de fin, « Retour au menu » puis créer/rejoindre une **seconde**
   room fonctionne — chemin qui laissait auparavant une session périmée tourner.
```

- [ ] **Step 4: Dérouler la checklist**

Exécuter les sections A, B et C ci-dessus. Toute case qui ne passe pas est un défaut à corriger avant de clore le ticket — ne pas cocher une étape non exécutée.

- [ ] **Step 5: Vérifier les contraintes de frontière**

```bash
grep -rn "extends Node\|get_tree\|\.tscn" core/
grep -rln "GameCore\|NetSession\|Protocol\.\|Reconciler\|Transport" presentation/
```

Expected : la première commande ne renvoie **rien** ; la seconde ne renvoie que `presentation/match_session.gd`. Les références au vocabulaire pur (`Intents.*`, `Stats.KEYS`, `GameState.Phase`, `CardRes`…) dans les presenters et les écrans sont normales et attendues.

- [ ] **Step 6: Commit**

```bash
git add presentation/scenes/match.gd docs/MANUAL-E2E.md
git commit -m "feat(presentation): bandeaux de panne, retour au lobby, checklist E2E manuelle"
```

---

## Récapitulatif des tests

| Fichier | Tests | Couvre |
|---|---|---|
| `tests/test_game_content.gd` | 2 | Chargement du contenu de production, échec propre |
| `tests/test_net_session.gd` (étendu) | +3 | `events_produced` hôte / invité / liste vide |
| `tests/test_match_session.gd` | 7 | Mode local complet, `submit`, signaux, `leave` |
| `tests/test_view_signature.gd` | 6 | Stabilité au minuteur, sensibilité au contenu (y compris au plat) |
| `tests/test_planning_presenter.gd` | 11 | Catalogues, bornes, main, plat, Intentions |
| `tests/test_card_playability_equivalence.gd` | 11 | Presenter ≡ `CardResolver.is_playable`, désignation de la cible, équivalence à travers le réseau |
| `tests/test_execution_presenter.gd` | 4 | Progression, non-divulgation de la main adverse, annonce des événements |
| `tests/test_judgment_presenter.gd` | 8 | Verdict, scores, révélation des deux plats, détail par critère |

Soit **52 tests neufs**, répartis par tâche : T1 +2 · T2 +3 · T3 +7 · T4 +0 · T5 +17 ·
T6 +0 · T7 +23 · T8 +0 · T9 +0. Cumuls attendus à la fin de chaque tâche :
**275 · 278 · 285 · 285 · 302 · 302 · 325 · 325 · 325**.

**Total attendu en fin de plan : 325 tests Godot** (273 au départ + 52), plus les 9 tests Node du relais, inchangés.

Le point de départ est 273 et non 129 : les vérifications IVVQ ont ajouté sept fichiers
que **le plan ne produit pas**, et dont l'effectif entre donc dans le point de départ et
jamais dans les deltas —

- `tests/test_presentation_plan4_contract.gd` (**41 tests**, ticket 020) : fige les
  hypothèses de ce plan sur `core/` et `net/`, et la couverture des critères de 022 et 023
  par les tâches qui les servent ;
- `tests/test_lobby_scene.gd` (**16 tests**, ticket 021) : couvre le câblage des scènes du
  lobby, que la suite headless ne touchait pas ;
- `tests/test_planning_screen.gd` (**17 tests**, ticket 022) : couvre la moitié ÉCRAN des
  cinq critères de 022 — le trajet double-clic → Intention → cœur → vue → widgets, que ni
  T5 (presenters purs) ni T6 (aucun test) ne touchaient ;
- `tests/test_execution_screen.gd` (**13 tests**, ticket 023) : moitié ÉCRAN des critères 1
  et 2 de 023 — timeline cochée par le temps réel du cœur, journal alimenté par
  `events_received`, aiguillage des quatre phases par la coquille ;
- `tests/test_judgment_screen.gd` (**15 tests**, ticket 023) : moitié ÉCRAN des critères 3,
  4 et 5 de 023 — les deux plats affichés, le détail par critère qui somme au score
  affiché, le bouton « Retour au menu » et la partie qu'on relance derrière ;
- `tests/test_end_to_end_match.gd` (**24 tests**, ticket 024) : la CHAÎNE, qu'aucun des
  précédents ne pouvait couvrir — une partie entière jouée du lobby au verdict en
  n'actionnant que les signaux qu'émettent les vrais gestes de souris, les trames
  `peer_left` / `peer_rejoined` / `host_left` / `room_closed` du relais suivies jusqu'au
  texte affiché, et les quatre relevés de revue reportés sur 024 (session périmée,
  cycle de références des transports, frontière de `presentation/`, fermeture de socket) ;
- `tests/test_food_wars_024_verification.gd` (**18 tests**, revue du ticket 024) : ce que le
  précédent ne pouvait pas attester lui-même — le duel joué à coups de vrais
  `InputEventMouseButton` poussés dans un viewport à la taille de la fenêtre livrée (le
  moteur choisit la cible, donc un widget hors écran ou recouvert fait tomber le test),
  l'invité qui traverse les trois écrans en suivant un hôte réel, la séquence pause →
  expiration → écran de fin, et la remesure des deux réserves de revue closes par une sonde
  de rendu depuis supprimée (fermeture de socket avec session vivante, géométrie de l'écran
  de planning avec sa contre-épreuve en fenêtre étroite).

Les quatre derniers existent parce que T8 et T9 sont déclarées « sans test » et que leur
**vérification manuelle** était le SEUL contrôle de plusieurs critères — un presenter juste
dont personne n'affiche le résultat laisse le critère non satisfait, suite verte et cases
cochées.

La réserve de T8 sur le `change_scene_to_file` du retour au menu **était fausse**, et le
dépôt le prouvait déjà : `tests/test_lobby_scene.gd` l'exerce pour de bon (appel réel, deux
`await get_tree().process_frame`, contrôle de `current_scene.scene_file_path`, démontage en
`after_each`). La même recette couvre désormais le bouton de l'écran de jugement et celui de
l'écran de fin. Ce qui reste hors de portée headless est le **rendu** seul — grisé,
infobulles réellement affichées, lisibilité —, et c'est ce que couvre la checklist de
`docs/MANUAL-E2E.md`.

Le **geste physique de souris** y figurait aussi : à tort. La revue de 024 l'a exercé sous
`gut_cmdln` en poussant de vrais `InputEventMouseButton` dans un viewport dimensionné à la
fenêtre livrée (`Viewport.push_input`) — c'est alors le test de survol du moteur qui désigne
le widget, donc un bouton hors écran, de taille nulle ou recouvert fait tomber le test. Le
**dimensionnement** est mesurable pour la même raison, et l'est.

Ces tests doivent rester verts pendant toute l'exécution du plan — sauf ceux qui décrivent
l'absence de `events_produced`, que la tâche T2 rend caducs et doit mettre à jour en même
temps qu'elle ajoute le signal.

> Le chiffre 273 est lui-même sous garde :
> `test_les_deltas_par_tache_somment_aux_cumuls_annonces` le recalcule à partir de
> `REFERENCE_TESTS` (129, figé) plus les tests de **tous** les fichiers listés dans
> `VERIFICATION_TEST_FILES`, comptés à l'exécution, et exige que le plan annonce la même
> valeur. Ajouter un fichier de vérification sans l'inscrire dans cette liste fait donc
> échouer le garde — c'est voulu. Les deux versions précédentes se sont trompées
> exactement là : la première codait 150 en dur alors que le fichier avait grandi, la
> seconde ne comptait que son propre fichier et n'a pas vu les 16 tests du second.
