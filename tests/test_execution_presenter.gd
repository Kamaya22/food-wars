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
