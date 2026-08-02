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
