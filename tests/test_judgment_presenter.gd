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
    # Identifiants réels du mode local : "dummy" < "local" alphabétiquement, donc un
    # simple tri placerait le joueur local en seconde ligne.
    var state := GameCore.start_match(_db, _db.match_config, 13, ["local", "dummy"])
    state.phase = GameState.Phase.JUDGMENT
    state.result = {"scores": {"dummy": 3.0, "local": 5.0}, "winner": "local"}
    var lines := JudgmentPresenter.verdict_lines(GameCore.get_view(_db, state, "local"), "local")
    assert_eq(lines.size(), 2)
    assert_string_contains(lines[0], "Vous")
    assert_string_contains(lines[1], "dummy")
