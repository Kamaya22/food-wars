extends GutTest

# La jouabilité d'une carte est recalculée dans PlanningPresenter à partir de la
# seule vue, parce que l'invité n'a pas de GameState. Ce test verrouille
# l'équivalence avec la règle du cœur : si CardResolver change, il casse ici.
#
# Sens de la correction, en cas d'échec : c'est TOUJOURS le presenter qui a tort.
# Le cœur est autoritaire — un presenter qui diverge produit au pire un grisé faux,
# tandis qu'un cœur modifié pour arranger la présentation change les règles du jeu.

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
# suivants existent pour ça, et ils ont été écrits pour faire tomber une divergence
# relevée en revue de food-wars-022, pas pour l'entériner :
#
#   CardResolver.target_id       → premier de `state.player_order` qui n'est pas le
#                                  lanceur (core/systems/card_resolver.gd:7)
#   PlanningPresenter._target_of → première clé de `view.opponents`
#
# L'ordre des joueurs est celui de la table, il n'a aucune raison d'être alphabétique.
# On le choisit donc ici à contre-emploi de l'alphabet : si le presenter triait ses
# clés, il désignerait "aa" là où le cœur désigne "zz", et le joueur verrait une carte
# active alors qu'elle est injouable — ou l'inverse.

func test_la_cible_suit_l_ordre_des_joueurs_et_non_l_alphabet():
    var state := GameCore.start_match(_db, _db.match_config, 5, ["p0", "zz", "aa"])
    state.phase = GameState.Phase.EXECUTION
    # "zz" vient en premier dans player_order : c'est LUI la cible du cœur, et c'est
    # lui qui exécute l'action liée. Un presenter qui trie viserait "aa", au repos.
    state.players["zz"].timeline = ["cuire"]
    state.players["zz"].exec_index = 0
    state.players["aa"].timeline = ["mixer"]
    state.players["aa"].exec_index = 0
    assert_true(bool(CardResolver.is_playable(state, "p0", _db.cards["card_saboter"])["ok"]),
        "prémisse : pour le cœur, la cible est zz et son action liée tourne")
    _assert_equivalent(state, "card_saboter", "cible / ordre de table")

func test_la_cible_suit_l_ordre_des_joueurs_meme_quand_l_alphabet_l_avantage():
    # Le symétrique, sans lequel le cas ci-dessus se satisferait d'un presenter qui
    # viserait toujours le DERNIER par ordre alphabétique. Ici l'action liée tourne
    # chez "aa", qui n'est pas la cible : les deux implémentations doivent refuser.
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
# Les cas ci-dessus travaillent tous sur une vue rendue par GameCore.get_view, donc
# sur la vue de l'HÔTE. L'invité, lui, ne reçoit pas cet objet : il reçoit du JSON.
# Un garde qui ne teste que le côté hôte laisserait passer une divergence qui ne se
# produit que sur le fil — exactement ce que ces tests existent pour empêcher.

func _guest_view_of(state: GameState, viewer: String) -> Dictionary:
    # Trajet réel : get_view → Protocol.build_snapshot → serialize → deserialize →
    # read_snapshot → Reconciler. C'est ce que current_view() rend chez l'invité.
    var msg := Protocol.build_snapshot(GameCore.get_view(_db, state, viewer), 1, 0)
    var restored: Dictionary = Protocol.read_snapshot(Protocol.deserialize(Protocol.serialize(msg)))["view"]
    var r := Reconciler.new()
    r.apply_snapshot(restored, 1, 0)
    return r.current_view()

func test_equivalence_tient_a_travers_le_reseau_en_1v1():
    # La configuration réellement livrée : deux joueurs. C'est le cas qui doit être
    # juste, et il l'est — avec un seul adversaire, tout choix le désigne.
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
    # CE TEST DOCUMENTE UN DÉFAUT, il ne le corrige pas — voir food-wars-030.
    #
    # `JSON.parse` rend les clés d'un dictionnaire triées alphabétiquement : l'ordre
    # d'insertion de `opponents`, qui est celui de `player_order` chez l'hôte, est
    # détruit sur le fil. À trois joueurs ou plus, la vue de l'invité ne contient donc
    # PLUS l'information nécessaire pour désigner la cible que le cœur désignera.
    #
    # Aucun choix de `_target_of` ne peut être juste des deux côtés : trier était juste
    # chez l'invité et faux chez l'hôte, ne pas trier fait l'inverse. Il faut que la vue
    # porte l'ordre de la table.
    #
    # Quand food-wars-030 sera fait, ce test ÉCHOUERA. C'est voulu : il faudra le
    # supprimer, et l'échec est le rappel que la limite n'existe plus.
    var state := GameCore.start_match(_db, _db.match_config, 5, ["p0", "zz", "aa"])
    var local_order: Array = (GameCore.get_view(_db, state, "p0")["opponents"] as Dictionary).keys()
    var guest_order: Array = (_guest_view_of(state, "p0")["opponents"] as Dictionary).keys()
    assert_eq(local_order, ["zz", "aa"], "chez l'hôte, l'ordre est celui de la table")
    assert_eq(guest_order, ["aa", "zz"], "sur le fil, JSON le remplace par l'ordre alphabétique")
    assert_ne(guest_order, local_order,
        "tant que ce test passe, la cible n'est pas dérivable de la vue de l'invité")
