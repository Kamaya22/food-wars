extends GutTest

# Régression du ticket food-wars-031 — « « Partie locale » relancée deux fois fuit
# ses transports : start_local() ne fait pas table rase ».
#
# Comportement retenu :
#   - start_local() fait table rase en tête, comme _open_socket() : la session
#     précédente, QUELLE QU'ELLE SOIT (locale ou relais), est fermée par leave()
#     avant qu'une nouvelle ne soit construite ;
#   - « fermée » veut dire détruite, pas seulement oubliée : chaque test mesure par
#     `weakref` que l'ancien transport n'existe plus ;
#   - la table rase est silencieuse : leave() n'émet aucun signal, donc ni le
#     lobby ni la coquille de match ne prennent le remplacement d'une partie pour
#     la fin de la nouvelle ;
#   - le refus faute de contenu (food-wars-025) reste inchangé : exactement un
#     session_ended par refus.
#
# Les tests de MatchSession travaillent sur une instance fraîche du script (hors
# arbre : _process ne tourne jamais, aucun socket n'est sondé). Seul le chemin par
# l'interface passe par l'autoload, que le lobby écoute.

const MATCH_SESSION_SCRIPT := "res://presentation/match_session.gd"
const LOBBY_SCENE := "res://presentation/scenes/lobby.tscn"
const MATCH_SCENE := "res://presentation/scenes/match.tscn"
const LOCAL_LABEL := "Partie locale (sans relais)"
const WINDOW := Vector2i(1152, 648)

# URL valide vers un port mort : connect_to_url() ne bloque pas, et ces tests ne
# sondent jamais le socket (instance hors arbre).
const DEAD_URL := "ws://127.0.0.1:9"

var _prod_db: ContentDB = null

func before_all():
    _prod_db = MatchSession.db()

func after_each():
    MatchSession.leave()
    var tree := get_tree()
    # Le lobby change de scène (différé) à match_started : on ne laisse pas la
    # coquille de match aux suites suivantes.
    if tree.current_scene != null and tree.current_scene.scene_file_path == MATCH_SCENE:
        var cs := tree.current_scene
        tree.current_scene = null
        cs.get_parent().remove_child(cs)
        cs.free()

func after_all():
    MatchSession.boot(_prod_db)

# --- utilitaires ---

func _session() -> Node:
    var ms = load(MATCH_SESSION_SCRIPT).new()
    autofree(ms)
    ms.boot(MatchContent.db())
    return ms

# Tous les signaux de MatchSession qu'un écran peut écouter.
func _record_signals(ms: Node) -> Dictionary:
    var rec := {"ended": [], "started": [], "paused": [], "resumed": [], "events": []}
    ms.session_ended.connect(func(r: String): rec["ended"].append(r))
    ms.match_started.connect(func(h: bool): rec["started"].append(h))
    ms.session_paused.connect(func(p: String): rec["paused"].append(p))
    ms.session_resumed.connect(func(p: String): rec["resumed"].append(p))
    ms.events_received.connect(func(e: Array): rec["events"].append(e))
    return rec

# Les deux moitiés de la paire InMemoryTransport de la partie locale en cours :
# l'hôte (tenu par MatchSession) et l'invité factice (tenu par sa NetSession).
func _local_pair(ms: Node) -> Array:
    return [weakref(ms._transport), weakref(ms._dummy._transport)]

func _find_button(root: Node, label: String) -> Button:
    for c in root.get_children():
        if c is Button and (c as Button).text == label:
            return c
        var found := _find_button(c, label)
        if found != null:
            return found
    return null

func _mouse_click(vp: Viewport, pos: Vector2, double: bool = false) -> void:
    var down := InputEventMouseButton.new()
    down.button_index = MOUSE_BUTTON_LEFT
    down.pressed = true
    down.double_click = double
    down.position = pos
    down.global_position = pos
    vp.push_input(down)
    var up := InputEventMouseButton.new()
    up.button_index = MOUSE_BUTTON_LEFT
    up.pressed = false
    up.position = pos
    up.global_position = pos
    vp.push_input(up)

# =============================================================================
# Reproduction du ticket : deux start_local() d'affilée
# =============================================================================

func test_deux_parties_locales_d_affilee_relachent_le_premier_transport():
    # Les trois lignes du ticket, telles quelles.
    var ms := _session()
    ms.start_local(1.0, 7)
    var first := weakref(ms._transport)
    ms.start_local(1.0, 8)
    ms.leave()
    assert_null(first.get_ref(), "le premier transport ne doit pas survivre à leave()")

func test_le_second_start_local_detruit_la_premiere_paire_sans_attendre_leave():
    var ms := _session()
    ms.start_local(1.0, 7)
    var pair := _local_pair(ms)
    var first_host := weakref(ms._session)
    var first_dummy := weakref(ms._dummy)
    ms.start_local(1.0, 8)
    assert_null(pair[0].get_ref(), "transport hôte de la 1re partie : détruit dès le remplacement")
    assert_null(pair[1].get_ref(), "transport de l'invité factice de la 1re partie : détruit aussi")
    assert_null(first_host.get_ref(), "la NetSession hôte de la 1re partie ne survit pas")
    assert_null(first_dummy.get_ref(), "l'invité factice de la 1re partie ne survit pas")

func test_la_seconde_partie_locale_reste_pleinement_jouable():
    var ms := _session()
    ms.start_local(1.0, 7)
    ms.start_local(1.0, 8)
    assert_true(ms.is_host())
    assert_eq(ms.local_id(), "local")
    assert_false(ms.view().is_empty(), "la nouvelle partie est ouverte")
    var pair := _local_pair(ms)
    assert_not_null(pair[0].get_ref(), "la table rase ne touche pas la nouvelle paire")
    assert_not_null(pair[1].get_ref())
    ms.leave()
    assert_null(pair[0].get_ref(), "et leave() la récupère à son tour")
    assert_null(pair[1].get_ref())

# =============================================================================
# Mélanges des deux points d'entrée : le second relâche le premier
# =============================================================================

func test_create_room_apres_une_partie_locale_relache_la_paire_locale():
    var ms := _session()
    ms.start_local(1.0, 7)
    var pair := _local_pair(ms)
    ms.create_room(DEAD_URL)
    assert_null(pair[0].get_ref(), "transport hôte local détruit par create_room()")
    assert_null(pair[1].get_ref(), "transport de l'invité factice détruit aussi")
    assert_null(ms._dummy, "l'invité factice n'a pas sa place dans une partie en relais")

func test_start_local_apres_create_room_ferme_et_relache_le_socket():
    var ms := _session()
    ms.create_room(DEAD_URL)
    ms._transport._dispatch('{"t":"room_ready","role":"host","seed":42,"opponent_id":"guest"}')
    assert_false(ms.view().is_empty(), "prérequis : une vraie session relais est ouverte")
    var socket: WebSocketTransport = ms._transport
    var watcher := weakref(socket)
    ms.start_local(1.0, 7)
    # Fermé, et pas seulement oublié : un socket simplement déréférencé attendrait
    # sa destruction pour tomber, et ne dirait rien au relais d'ici là.
    assert_null(socket._peer, "start_local() doit FERMER le socket de la partie relais")
    socket = null
    assert_null(watcher.get_ref(), "puis le relâcher : plus personne ne le tient")
    assert_true(ms._transport is InMemoryTransport, "la partie locale a bien pris la place")

func test_start_local_apres_create_room_sans_room_ready_ferme_aussi_le_socket():
    # Cas du joueur qui crée une room, se lasse d'attendre et lance une partie locale.
    var ms := _session()
    ms.create_room(DEAD_URL)
    var socket: WebSocketTransport = ms._transport
    var watcher := weakref(socket)
    ms.start_local(1.0, 7)
    assert_null(socket._peer, "le socket en attente d'adversaire est fermé")
    socket = null
    assert_null(watcher.get_ref())

# =============================================================================
# La table rase est silencieuse : rien que l'UI prendrait pour une fin de partie
# =============================================================================

func test_leave_n_emet_aucun_signal():
    var ms := _session()
    ms.start_local(1.0, 7)
    var rec := _record_signals(ms)
    ms.leave()
    assert_eq(rec["ended"], [], "leave() n'émet pas session_ended")
    assert_eq(rec["paused"], [])
    assert_eq(rec["resumed"], [])
    assert_eq(rec["events"], [])
    assert_eq(rec["started"], [])

func test_remplacer_une_partie_locale_n_emet_aucun_session_ended():
    var ms := _session()
    ms.start_local(1.0, 7)
    var rec := _record_signals(ms)
    ms.start_local(1.0, 8)
    assert_eq(rec["ended"], [],
        "la fin de l'ancienne partie ne doit pas parvenir à l'UI : elle la lirait "
        + "comme la fin de la nouvelle")
    assert_eq(rec["paused"], [], "ni comme une pause de l'adversaire")
    assert_eq(rec["started"], [true], "seul le démarrage de la nouvelle partie est annoncé")

func test_remplacer_une_partie_relais_par_une_partie_locale_n_emet_aucun_session_ended():
    var ms := _session()
    ms.create_room(DEAD_URL)
    ms._transport._dispatch('{"t":"room_ready","role":"host","seed":42,"opponent_id":"guest"}')
    var rec := _record_signals(ms)
    ms.start_local(1.0, 7)
    assert_eq(rec["ended"], [], "fermer le socket de l'ancienne partie ne dit rien à l'UI")
    assert_eq(rec["paused"], [])
    assert_eq(rec["started"], [true])

func test_la_coquille_de_match_ne_voit_pas_la_nouvelle_partie_comme_terminee():
    MatchSession.boot(MatchContent.db())
    MatchSession.start_local(1.0, 1234)
    var shell: Control = (load(MATCH_SCENE) as PackedScene).instantiate()
    add_child_autofree(shell)
    MatchSession.start_local(1.0, 4321)
    assert_false(shell.is_ended(), "la coquille ne bascule pas sur l'écran de fin")
    MatchSession._process(0.016)
    assert_false(shell.is_ended(), "ni à la frame suivante, sur la nouvelle partie")

# =============================================================================
# Refus faute de contenu (food-wars-025) : inchangé par la table rase
# =============================================================================

func test_refus_sans_contenu_apres_une_partie_locale_un_seul_session_ended():
    var ms := _session()
    ms.start_local(1.0, 7)
    var pair := _local_pair(ms)
    ms.boot(ContentDB.new())
    var rec := _record_signals(ms)
    ms.start_local(1.0, 8)
    assert_eq(rec["ended"].size(), 1, "exactement un session_ended par refus")
    if rec["ended"].size() == 1:
        assert_string_contains(String(rec["ended"][0]), ms.CONTENT_MISSING_REASON)
    assert_eq(rec["started"], [], "aucune partie ne démarre")
    assert_null(ms._transport, "aucun transport ne reste ouvert")
    assert_null(pair[0].get_ref(), "la partie précédente est tout de même récupérée")
    assert_null(pair[1].get_ref())

func test_deux_refus_sans_contenu_deux_session_ended():
    var ms := _session()
    ms.boot(ContentDB.new())
    var rec := _record_signals(ms)
    ms.start_local(1.0, 1)
    ms.start_local(1.0, 2)
    assert_eq(rec["ended"].size(), 2, "un session_ended par refus, pas plus")

# =============================================================================
# Le chemin par l'interface : double-clic sur « Partie locale » dans une frame
# =============================================================================

func test_double_clic_sur_partie_locale_ne_laisse_qu_une_paire_vivante():
    MatchSession.boot(MatchContent.db())
    var vp := SubViewport.new()
    vp.size = WINDOW
    vp.handle_input_locally = true
    add_child_autofree(vp)
    var lobby: Control = (load(LOBBY_SCENE) as PackedScene).instantiate()
    autofree(lobby)
    vp.add_child(lobby)
    await get_tree().process_frame
    await get_tree().process_frame

    var btn := _find_button(lobby, LOCAL_LABEL)
    assert_not_null(btn, "le lobby porte le bouton de partie locale")
    if btn == null:
        return
    # Une paire relevée à chaque démarrage, au moment où match_started est émis.
    var pairs: Array = []
    var on_started := func(_h: bool): pairs.append(_local_pair(MatchSession))
    MatchSession.match_started.connect(on_started)

    var center := btn.get_global_rect().get_center()
    _mouse_click(vp, center)
    _mouse_click(vp, center, true)     # même frame : la scène n'a pas encore changé
    MatchSession.match_started.disconnect(on_started)

    assert_eq(pairs.size(), 2, "prérequis du ticket : le double-clic démarre deux parties")
    if pairs.size() != 2:
        return
    assert_null(pairs[0][0].get_ref(), "la paire de la 1re partie est détruite (hôte)")
    assert_null(pairs[0][1].get_ref(), "la paire de la 1re partie est détruite (invité factice)")
    assert_not_null(pairs[1][0].get_ref(), "seule la paire de la 2de partie est vivante")
    assert_not_null(pairs[1][1].get_ref())

    MatchSession.leave()
    assert_null(pairs[1][0].get_ref(), "et leave() la récupère")
    assert_null(pairs[1][1].get_ref())
    await get_tree().process_frame     # laisse passer le changement de scène différé
