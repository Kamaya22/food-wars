extends GutTest

# Régression du ticket food-wars-029 — « Un événement aléatoire tiré en phase de
# PLANNING n'est annoncé sur aucun écran », et son cas voisin (événement tiré sur
# le tick qui fait basculer EXÉCUTION → JUGEMENT, journalisé dans un écran détruit
# aussitôt).
#
# Invariant visé : tout `event_fired` est affiché par l'écran MONTÉ, et reste
# lisible au moins à la frame suivante — quelle que soit la phase, y compris à
# travers un changement d'écran. Les deux côtés de la couture réseau sont couverts :
# l'hôte (partie locale) et l'invité (trames réelles injectées dans le transport).
#
# Contenu : la fixture de la suite, augmentée LOCALEMENT d'un événement fenêtré
# planning. content/source n'est pas touché.

const MATCH_SCENE := "res://presentation/scenes/match.tscn"
const LIGNE_RUMEUR := "⚡ Rumeur de couloir"
const LIGNE_COUPURE := "⚡ Coupure de courant"

var _prod_db: ContentDB = null
var _db: ContentDB = null
var _relay: SilentRelay = null

# Côté invité : l'état de l'hôte est tenu par le test, ses trames sont injectées.
var _host_state: GameState = null
var _tick_id: int = 0

func before_all():
    _prod_db = MatchSession.db()

func before_each():
    var raw := ValidContent.make()
    (raw["events"] as Array).append({
        "id": "rumeur", "name": "Rumeur de couloir", "trigger_window": "planning",
        "effect": {"stats": {"umami": 1}},
    })
    var res := ContentLoader.load_from_dict(raw)
    assert_true(res.ok, "contenu de test invalide : %s" % str(res.errors))
    _db = res.db
    MatchSession.boot(_db)
    _relay = SilentRelay.new()
    _relay.start()
    _host_state = null
    _tick_id = 0

func after_each():
    MatchSession.leave()
    _relay.stop()

func after_all():
    MatchSession.boot(_prod_db)

# --- utilitaires ---

func _shell() -> Control:
    var scene: PackedScene = load(MATCH_SCENE)
    var m: Control = scene.instantiate()
    add_child_autofree(m)          # _ready() → abonnements de la coquille
    return m

func _lines(screen: Control) -> Array:
    var out: Array = []
    if screen == null or not ("_events" in screen):
        return out
    var list: ItemList = screen._events
    for i in range(list.item_count):
        out.append(list.get_item_text(i))
    return out

func _local_shell() -> Control:
    MatchSession.start_local(1.0, 1234)
    var shell := _shell()
    MatchSession._process(0.0)     # monte l'écran de planning
    return shell

# --- invité : trames réelles de l'hôte, injectées dans le vrai transport ---

func _guest_shell() -> Control:
    MatchSession.join_room("WOK7", _relay.url())
    _transport()._dispatch('{"t":"room_ready","role":"guest","seed":4242,"opponent_id":"host"}')
    _host_state = GameCore.start_match(_db, _db.match_config, 4242, ["host", "guest"])
    var shell := _shell()
    _send_tick([])                 # premier snapshot : l'écran de planning se monte
    return shell

func _transport() -> WebSocketTransport:
    return MatchSession._transport as WebSocketTransport

# Reproduit `NetSession._broadcast` côté fil : trame d'événements PUIS snapshot,
# puis une frame de MatchSession (qui émet view_updated).
func _send_tick(events: Array) -> void:
    _tick_id += 1
    _transport()._dispatch(Protocol.serialize(Protocol.build_events(events)))
    var view := GameCore.get_view(_db, _host_state, "guest")
    _transport()._dispatch(Protocol.serialize(Protocol.build_snapshot(view, _tick_id, 0)))
    MatchSession._process(0.0)

func _host_tick(delta: float) -> void:
    _send_tick(GameCore.tick(_db, _host_state, delta)["events"])

# =============================================================================
# Étapes de reproduction du ticket — événement fenêtré planning
# =============================================================================

func test_le_coeur_tire_bien_l_evenement_en_planning():
    # Prérequis du ticket, étape 3 : sans lui, les tests d'écran seraient vides.
    var state := GameCore.start_match(_db, _db.match_config, 1, ["p0", "p1"])
    state.event_timer_left = 0.1
    var events: Array = GameCore.tick(_db, state, 1.0)["events"]
    assert_eq(state.phase, GameState.Phase.PLANNING)
    assert_eq(events, [{"type": "event_fired", "event_id": "rumeur", "description": "Rumeur de couloir"}])

func test_hote_un_evenement_tire_en_planning_est_annonce_sur_l_ecran_de_planning():
    var shell := _local_shell()
    assert_true(shell._screen is PlanningScreen)
    MatchSession._session.host_state().event_timer_left = 0.1
    MatchSession._process(1.0)
    assert_true(shell._screen is PlanningScreen, "toujours en planning")
    assert_eq(_lines(shell._screen), [LIGNE_RUMEUR], "l'écran de planning annonce l'événement")
    MatchSession._process(0.016)
    assert_eq(_lines(shell._screen), [LIGNE_RUMEUR], "l'annonce survit à la frame suivante")

func test_l_ecran_de_planning_n_annonce_pas_un_refus_comme_un_evenement():
    var shell := _local_shell()
    MatchSession.submit(PlanningPresenter.add_ingredient("inexistant"))
    var screen: PlanningScreen = shell._screen
    assert_eq(_lines(screen), [], "un refus n'est pas un événement du hasard")
    assert_true(screen._rejection.text.contains("Action refusée"),
        "le refus garde son propre label (food-wars-027), vu : %s" % screen._rejection.text)

# =============================================================================
# Cas voisin — l'événement tiré sur le tick qui change d'écran
# =============================================================================

func test_hote_un_evenement_tire_sur_le_tick_execution_vers_jugement_est_visible_apres_la_bascule():
    var shell := _local_shell()
    var state: GameState = MatchSession._session.host_state()
    PhaseMachine.enter_execution(state)
    MatchSession._process(0.0)
    assert_true(shell._screen is ExecutionScreen, "prérequis : écran d'exécution monté")
    state.phase_time_left = 0.5
    state.event_timer_left = 0.1
    MatchSession._process(1.0)     # même tick : coupure tirée, puis bascule en jugement
    assert_true(shell._screen is JudgmentScreen, "le tick a basculé en jugement")
    assert_eq(_lines(shell._screen), [LIGNE_COUPURE],
        "l'événement du dernier tick d'exécution est lisible sur l'écran monté")
    MatchSession._process(0.016)
    assert_eq(_lines(shell._screen), [LIGNE_COUPURE], "…et le reste à la frame suivante")

func test_hote_un_evenement_tire_sur_le_tick_planning_vers_execution_est_visible_apres_la_bascule():
    var shell := _local_shell()
    var state: GameState = MatchSession._session.host_state()
    state.phase_time_left = 0.5
    state.event_timer_left = 0.1
    MatchSession._process(1.0)
    assert_true(shell._screen is ExecutionScreen, "le minuteur a basculé en exécution")
    assert_eq(_lines(shell._screen), [LIGNE_RUMEUR],
        "l'événement du dernier tick de planning suit le joueur sur l'écran d'exécution")

func test_un_evenement_n_est_transmis_qu_une_fois_au_nouvel_ecran():
    var shell := _local_shell()
    var state: GameState = MatchSession._session.host_state()
    state.phase_time_left = 0.5
    state.event_timer_left = 0.1
    MatchSession._process(1.0)
    MatchSession._process(0.016)
    MatchSession._process(0.016)
    assert_eq(_lines(shell._screen), [LIGNE_RUMEUR], "pas de doublon aux frames suivantes")

# =============================================================================
# Même résultat chez l'invité
# =============================================================================

func test_invite_un_evenement_tire_en_planning_est_annonce_sur_l_ecran_de_planning():
    var shell := _guest_shell()
    assert_true(shell._screen is PlanningScreen, "prérequis : écran de planning monté chez l'invité")
    _host_state.event_timer_left = 0.1
    _host_tick(1.0)
    assert_true(shell._screen is PlanningScreen)
    assert_eq(_lines(shell._screen), [LIGNE_RUMEUR], "l'invité voit l'annonce en planning")

func test_invite_un_evenement_tire_sur_le_tick_execution_vers_jugement_est_visible_apres_la_bascule():
    var shell := _guest_shell()
    PhaseMachine.enter_execution(_host_state)
    _send_tick([])
    assert_true(shell._screen is ExecutionScreen, "prérequis : écran d'exécution monté chez l'invité")
    _host_state.phase_time_left = 0.5
    _host_state.event_timer_left = 0.1
    _host_tick(1.0)
    assert_true(shell._screen is JudgmentScreen, "le tick a basculé en jugement")
    assert_eq(_lines(shell._screen), [LIGNE_COUPURE],
        "l'invité lit l'événement sur l'écran monté après la bascule")
    MatchSession._process(0.016)
    assert_eq(_lines(shell._screen), [LIGNE_COUPURE], "…et le relit à la frame suivante")
