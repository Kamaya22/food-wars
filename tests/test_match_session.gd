extends GutTest

# L'autoload ne porte pas de `class_name` (Godot 4 refuse la collision avec le nom
# d'autoload), on le charge donc par chemin. Bénéfice au passage : il devient
# testable headless, en pompant `_process` à la main.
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
