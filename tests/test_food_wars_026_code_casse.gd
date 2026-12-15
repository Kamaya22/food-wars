extends GutTest

# Régression du ticket food-wars-026 : « Code de room sensible à la casse : saisi
# en minuscules, il est refusé ».
#
# relay/relay.js ne génère que des codes en majuscules et les retrouve par
# Map.get(code) exact. Un code dicté à l'oral et tapé en minuscules recevait donc
# `unknown_code` alors qu'il désignait la bonne room. Le lobby normalise
# désormais la saisie (strip_edges() puis to_upper()) avant de l'envoyer ; le
# relais fait de même en défense en profondeur (relay/relay.test.js).
#
# Même câblage que tests/test_lobby_scene.gd : vraie scène de lobby, singleton
# MatchSession, trames du relais injectées dans WebSocketTransport._dispatch().

const LOBBY_SCENE := "res://presentation/scenes/lobby.tscn"

var _prod_db: ContentDB = null

func before_all():
    # Fixture de contenu : content/compiled/ est gitignoré (cf. food-wars-025).
    _prod_db = MatchSession.db()
    MatchSession.boot(MatchContent.db())

func after_all():
    MatchSession.boot(_prod_db)

func after_each():
    MatchSession.leave()
    var tree := get_tree()
    if tree.current_scene != null:
        var cs := tree.current_scene
        tree.current_scene = null
        cs.get_parent().remove_child(cs)
        cs.free()

func _lobby() -> Control:
    var node: Control = (load(LOBBY_SCENE) as PackedScene).instantiate()
    add_child_autofree(node)
    return node

func _find_button(root: Node, label: String) -> Button:
    for c in root.get_children():
        if c is Button and (c as Button).text == label:
            return c
        var found := _find_button(c, label)
        if found != null:
            return found
    return null

func _transport() -> WebSocketTransport:
    return MatchSession._transport as WebSocketTransport

func test_un_code_en_minuscules_rejoint_la_partie():
    var lobby := _lobby()
    lobby._code_input.text = "wok7"
    _find_button(lobby, "Rejoindre").pressed.emit()
    assert_eq(_transport()._pending_control, {"t": "join", "code": "WOK7"},
        "la trame join porte le code tel que le relais l'a généré")
    # Réponse réelle du relais à une jointure réussie.
    _transport()._dispatch('{"t":"room_ready","role":"guest","seed":4242,"opponent_id":"host"}')
    assert_eq(lobby._status.text, "Match démarré (invité)",
        "un code en minuscules rejoint la partie comme son équivalent en majuscules")
    # Le lobby a demandé la scène de match (différé) : on la laisse s'appliquer
    # pour qu'after_each() la démonte ici plutôt que dans un test suivant.
    await get_tree().process_frame
    await get_tree().process_frame

func test_un_code_inexistant_en_minuscules_affiche_toujours_unknown_code():
    var lobby := _lobby()
    lobby._code_input.text = " zzzz "
    _find_button(lobby, "Rejoindre").pressed.emit()
    assert_eq(_transport()._pending_control, {"t": "join", "code": "ZZZZ"})
    _transport()._dispatch('{"t":"error","reason":"unknown_code"}')
    assert_eq(lobby._status.text, "Session terminée : relais : unknown_code",
        "la normalisation ne masque pas un code réellement inexistant")
