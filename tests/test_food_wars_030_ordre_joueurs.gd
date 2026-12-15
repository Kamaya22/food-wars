extends GutTest

# Régression food-wars-030 — la vue sérialisée perdait l'ordre des joueurs.
#
# `JSON.parse` rend les clés d'un dictionnaire triées alphabétiquement : chez
# l'invité, l'ordre d'insertion de `opponents` et de `result.scores` n'est plus
# celui de la table. La vue porte désormais `player_order` (un Array, dont l'ordre
# survit à JSON) et la présentation ne lit plus l'ordre des joueurs ailleurs.
#
# Chaque cas compare l'HÔTE (vue rendue par get_view) et l'INVITÉ (la même vue
# après le trajet réel du réseau), à trois joueurs, sur une table choisie à
# contre-emploi de l'alphabet : ["p0", "zz", "aa"]. À deux joueurs, tout choix
# désigne l'unique adversaire et rien ne serait départagé.

const TABLE := ["p0", "zz", "aa"]

var _db: ContentDB

func before_all():
    _db = MatchContent.db()

func _host_view_of(state: GameState, viewer: String) -> Dictionary:
    return GameCore.get_view(_db, state, viewer)

func _guest_view_of(state: GameState, viewer: String) -> Dictionary:
    # Trajet réel : get_view → Protocol.build_snapshot → serialize → deserialize →
    # read_snapshot → Reconciler. C'est ce que current_view() rend chez l'invité.
    var msg := Protocol.build_snapshot(GameCore.get_view(_db, state, viewer), 1, 0)
    var restored: Dictionary = Protocol.read_snapshot(Protocol.deserialize(Protocol.serialize(msg)))["view"]
    var r := Reconciler.new()
    r.apply_snapshot(restored, 1, 0)
    return r.current_view()

func _execution_state() -> GameState:
    var state := GameCore.start_match(_db, _db.match_config, 5, TABLE)
    state.phase = GameState.Phase.EXECUTION
    return state

# --- Le transport : player_order traverse le fil intact ---

func test_player_order_survit_au_trajet_reseau():
    var state := _execution_state()
    var guest := _guest_view_of(state, "p0")
    assert_true(guest.has("player_order"), "la vue reçue par l'invité doit porter player_order")
    assert_eq(typeof(guest.get("player_order")), TYPE_ARRAY, "player_order est un Array")
    assert_eq(guest.get("player_order"), TABLE, "l'ordre de la table survit à JSON")
    # Prémisse du ticket, gardée ici pour que ces tests restent discriminants : les
    # clés de `opponents` sont, elles, réordonnées par JSON.
    assert_eq((guest["opponents"] as Dictionary).keys(), ["aa", "zz"],
        "prémisse : JSON trie les clés de opponents")

# --- Désignation de la cible : PlanningPresenter._target_of ≡ CardResolver.target_id ---

func _assert_cible_equivalente(state: GameState, label: String) -> void:
    var card: CardRes = _db.cards["card_saboter"]
    var expected := CardResolver.is_playable(state, "p0", card)
    var on_host := PlanningPresenter.card_playable(_host_view_of(state, "p0"), card)
    var on_guest := PlanningPresenter.card_playable(_guest_view_of(state, "p0"), card)
    assert_eq(bool(on_host["ok"]), bool(expected["ok"]), "%s : hôte ≠ cœur" % label)
    assert_eq(bool(on_guest["ok"]), bool(expected["ok"]), "%s : invité ≠ cœur" % label)

func test_cible_identique_hote_et_invite_quand_la_cible_de_table_cuit():
    # card_saboter cible l'adversaire et est liée à "cuire". La cible du cœur est
    # "zz", premier de la table après le lanceur ; c'est lui qui cuit.
    var state := _execution_state()
    state.players["zz"].timeline = ["cuire"]
    state.players["zz"].exec_index = 0
    state.players["aa"].timeline = ["mixer"]
    state.players["aa"].exec_index = 0
    assert_true(bool(CardResolver.is_playable(state, "p0", _db.cards["card_saboter"])["ok"]),
        "prémisse : la cible du cœur est zz, qui cuit")
    _assert_cible_equivalente(state, "zz cuit")

func test_cible_identique_hote_et_invite_quand_l_alphabet_trompe():
    # Le symétrique : c'est "aa", premier par ordre alphabétique, qui cuit. Le cœur
    # refuse ; un presenter qui lirait les clés triées par JSON accepterait.
    var state := _execution_state()
    state.players["zz"].timeline = ["mixer"]
    state.players["zz"].exec_index = 0
    state.players["aa"].timeline = ["cuire"]
    state.players["aa"].exec_index = 0
    assert_false(bool(CardResolver.is_playable(state, "p0", _db.cards["card_saboter"])["ok"]),
        "prémisse : la cible du cœur est zz, qui ne cuit pas")
    _assert_cible_equivalente(state, "aa cuit")

func test_cible_identique_quand_le_lanceur_n_est_pas_premier_a_la_table():
    # Lanceur "zz" : la cible du cœur est "p0", premier de la table. Chez l'hôte les
    # clés de opponents sont ["p0", "aa"], chez l'invité JSON les rend ["aa", "p0"].
    var state := _execution_state()
    state.players["p0"].timeline = ["cuire"]
    state.players["p0"].exec_index = 0
    state.players["aa"].timeline = ["mixer"]
    state.players["aa"].exec_index = 0
    var card: CardRes = _db.cards["card_saboter"]
    var expected := CardResolver.is_playable(state, "zz", card)
    assert_true(bool(expected["ok"]), "prémisse : pour zz, la cible du cœur est p0, qui cuit")
    var on_host := PlanningPresenter.card_playable(_host_view_of(state, "zz"), card)
    var on_guest := PlanningPresenter.card_playable(_guest_view_of(state, "zz"), card)
    assert_eq(bool(on_host["ok"]), bool(expected["ok"]), "lanceur zz : hôte ≠ cœur")
    assert_eq(bool(on_guest["ok"]), bool(expected["ok"]), "lanceur zz : invité ≠ cœur")

# --- Ordre des adversaires à l'écran d'exécution ---

func _row_ids(rows: Array) -> Array:
    var out: Array = []
    for r in rows:
        out.append(String(r["id"]))
    return out

func test_opponent_rows_suit_l_ordre_de_table_chez_l_hote_et_l_invite():
    var state := _execution_state()
    var on_host := _row_ids(ExecutionPresenter.opponent_rows(_db, _host_view_of(state, "p0")))
    var on_guest := _row_ids(ExecutionPresenter.opponent_rows(_db, _guest_view_of(state, "p0")))
    assert_eq(on_host, ["zz", "aa"], "hôte : ordre de la table")
    assert_eq(on_guest, ["zz", "aa"], "invité : ordre de la table, pas l'alphabet")

# --- Jugement : plat adverse et lignes de verdict ---

func _judged_state() -> GameState:
    var state := GameCore.start_match(_db, _db.match_config, 13, TABLE)
    state.players["p0"].ingredients = ["boeuf"]
    state.players["zz"].ingredients = ["tomate"]
    state.players["aa"].ingredients = ["sucre"]
    PhaseMachine.enter_judgment(_db, state)
    return state

func test_plat_adverse_est_celui_du_premier_adversaire_de_table_des_deux_cotes():
    var state := _judged_state()
    var expected: Dictionary = Dish.compute(_db, state.players["zz"])
    assert_ne(expected, Dish.compute(_db, state.players["aa"]),
        "prémisse : les plats de zz et aa diffèrent")
    for label in ["hôte", "invité"]:
        var view := _host_view_of(state, "p0") if label == "hôte" else _guest_view_of(state, "p0")
        var rows := JudgmentPresenter.dish_comparison(view)
        for row in rows:
            assert_eq(int(row["theirs"]), int(expected.get(row["stat"], 0)),
                "%s : la colonne adverse de %s doit être le plat de zz" % [label, row["stat"]])

func test_verdict_lines_suit_l_ordre_de_table_chez_l_hote_et_l_invite():
    var state := _judged_state()
    var on_host := JudgmentPresenter.verdict_lines(_host_view_of(state, "p0"), "p0")
    var on_guest := JudgmentPresenter.verdict_lines(_guest_view_of(state, "p0"), "p0")
    assert_eq(on_host.size(), 3)
    assert_eq(on_guest, on_host, "l'invité doit lire les mêmes lignes que l'hôte")
    assert_true(String(on_guest[1]).begins_with("zz"), "après le joueur local vient zz")
    assert_true(String(on_guest[2]).begins_with("aa"), "puis aa")

# --- Repli : vue sans player_order (ancienne vue, vue construite à la main) ---

func _hand_built_view() -> Dictionary:
    return {
        "phase": GameState.Phase.EXECUTION,
        "you": {"timeline": [], "exec_index": 0, "dish": {}},
        "opponents": {
            "zz": {"timeline": ["cuire"], "exec_index": 0, "dish": {"umami": 1}},
            "aa": {"timeline": ["mixer"], "exec_index": 0, "dish": {"umami": 2}},
        },
        "result": {"scores": {"p0": 1.0, "zz": 2.0, "aa": 3.0}, "winner": ""},
    }

func test_sans_player_order_on_retombe_sur_l_ordre_des_cles():
    var view := _hand_built_view()
    assert_eq(_row_ids(ExecutionPresenter.opponent_rows(_db, view)), ["zz", "aa"])
    assert_true(bool(PlanningPresenter.card_playable(view, _db.cards["card_saboter"])["ok"]),
        "sans player_order, la cible est la première clé de opponents (zz, qui cuit)")
    var lines := JudgmentPresenter.verdict_lines(view, "p0")
    assert_eq(lines.size(), 3)
    assert_true(String(lines[1]).begins_with("zz"))

func test_un_adversaire_absent_de_player_order_reste_affiche():
    # player_order incomplet : aucune ligne ne disparaît, les ids non listés suivent.
    var view := _hand_built_view()
    view["player_order"] = ["p0", "aa"]
    assert_eq(_row_ids(ExecutionPresenter.opponent_rows(_db, view)), ["aa", "zz"])
