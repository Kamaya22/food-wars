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
