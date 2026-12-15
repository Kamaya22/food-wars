extends GutTest

# Vérification IVVQ groupée du lot backlog 2026-12-15 — tests d'INTÉGRATION.
#
# Les tickets 026 à 036 ont été corrigés un à un, chacun avec ses propres tests,
# et plusieurs ont retouché les mêmes fichiers (match_session.gd, match.gd,
# planning_screen.gd, websocket_transport.gd). Ces tests jouent une vraie partie
# réseau, hôte ET invité, à travers un relais qui parle le vrai protocole sur de
# vrais sockets WebSocket (tests/fixtures/pair_relay.gd), et vérifient que les
# correctifs tiennent ENSEMBLE :
#
#   026  code de room saisi en minuscules dans le vrai lobby → rejoint la partie
#   027  refus d'Intention puis action valide → le refus s'efface, chez l'invité
#        (trajet réseau réel) comme chez l'hôte innocent (refus diffusé aux deux)
#   028  contenu désaccordé hôte/invité : id inconnu affiché en repli, et le clic
#        sur la ligne APRÈS l'inconnu retire le bon créneau chez l'hôte
#   029  événement fenêtré planning annoncé des deux côtés, y compris sur le tick
#        PLANNING → EXÉCUTION, dans l'ordre de diffusion RÉEL de NetSession (pas
#        une copie à la main) ; « Retour au menu » puis nouvelle partie : pas de
#        ligne en double
#   030  player_order arrive en Array chez l'invité ; table à trois sur un
#        transport qui passe par JSON (le relais n'apparie que deux joueurs)
#   031  nouvelle partie après une partie relais : l'ancien socket est relâché
#   035  le relais tombe en pleine partie, sockets OUVERTS → « Connexion au relais
#        perdue. » des deux côtés
#   036  toute la partie passe par la vraie boucle poll()
#
# Deux MatchSession : l'autoload (le seul que les écrans connaissent) porte l'UI,
# l'autre est une instance du même script, pilotée à la main.

const MATCH_SESSION_SCRIPT := "res://presentation/match_session.gd"
const LOBBY_SCENE := "res://presentation/scenes/lobby.tscn"
const MATCH_SCENE := "res://presentation/scenes/match.tscn"
const BUDGET_MS := 5000
const LIGNE_RUMEUR := "⚡ Rumeur de couloir"
const RELAIS_PERDU := "Connexion au relais perdue."

var _prod_db: ContentDB = null
var _db: ContentDB = null          # contenu de l'autoload
var _host_db: ContentDB = null     # contenu de l'hôte, quand il diffère (028)
var _relay: PairRelay = null
var _other: Node = null
var _lobby: Control = null

func before_all():
    _prod_db = MatchSession.db()

func after_all():
    MatchSession.boot(_prod_db)

func before_each():
    _db = _content(false)
    _host_db = _content(true)
    MatchSession.boot(_db)
    _relay = PairRelay.new()
    _relay.start()
    _other = load(MATCH_SESSION_SCRIPT).new()

func after_each():
    MatchSession.leave()
    if _other != null:
        _other.leave()
        _other.free()
        _other = null
    _relay.stop()
    if _lobby != null and is_instance_valid(_lobby):
        _lobby.free()
    _lobby = null
    var tree := get_tree()
    if tree.current_scene != null:
        var cs := tree.current_scene
        tree.current_scene = null
        cs.get_parent().remove_child(cs)
        cs.free()

# --- utilitaires ---

# Fixture de la suite + événement fenêtré planning (029). `extra` : l'hôte connaît
# en plus un ingrédient et une action que l'invité n'a pas (028).
func _content(extra: bool) -> ContentDB:
    var raw := ValidContent.make()
    (raw["events"] as Array).append({
        "id": "rumeur", "name": "Rumeur de couloir", "trigger_window": "planning",
        "effect": {"stats": {"umami": 1}},
    })
    if extra:
        (raw["ingredients"] as Array).append({"id": "safran", "name": "Safran", "cost": 2,
            "stats": {"umami": 1}, "tags": ["epice"]})
        (raw["actions"] as Array).append({"id": "flamber", "name": "Flamber",
            "base_duration_sec": 10, "effect": {"stats": {"gras": 1}}})
    var res := ContentLoader.load_from_dict(raw)
    assert(res.ok, "contenu de test invalide : %s" % str(res.errors))
    return res.db

func _find_button(root: Node, label: String) -> Button:
    for c in root.get_children():
        if c is Button and (c as Button).text == label:
            return c
        var found := _find_button(c, label)
        if found != null:
            return found
    return null

func _label_texts(root: Node, out: Array = []) -> Array:
    for c in root.get_children():
        if c is Label:
            out.append((c as Label).text)
        _label_texts(c, out)
    return out

func _items(list: ItemList) -> Array:
    var out: Array = []
    for i in range(list.item_count):
        out.append(list.get_item_text(i))
    return out

func _index_starting_with(list: ItemList, prefix: String) -> int:
    for i in range(list.item_count):
        if list.get_item_text(i).begins_with(prefix):
            return i
    return -1

# Fait tourner relais, hôte et invité (temps de jeu figé) jusqu'à `cond`.
func _pump(cond: Callable) -> bool:
    var start := Time.get_ticks_msec()
    while Time.get_ticks_msec() - start < BUDGET_MS:
        _relay.pump()
        _other._process(0.0)
        MatchSession._process(0.0)
        if cond.call():
            return true
        OS.delay_msec(2)
    return false

# Quelques tours sans condition, pour laisser passer d'éventuels doublons.
func _spin(n: int) -> void:
    for i in range(n):
        _relay.pump()
        _other._process(0.0)
        MatchSession._process(0.0)
        OS.delay_msec(2)

func _new_lobby() -> Control:
    _lobby = (load(LOBBY_SCENE) as PackedScene).instantiate()
    add_child(_lobby)
    return _lobby

# Laisse le changement de scène différé du lobby s'appliquer, puis démonte le
# lobby du test (sinon il réagirait aussi aux match_started suivants).
func _shell_after_scene_change() -> Control:
    await get_tree().process_frame
    await get_tree().process_frame
    if _lobby != null and is_instance_valid(_lobby):
        _lobby.free()
    _lobby = null
    var cs := get_tree().current_scene
    assert_not_null(cs, "le lobby a monté la scène de match")
    if cs != null:
        assert_eq(cs.scene_file_path, MATCH_SCENE)
    return cs

# Intentions envoyées par l'invité depuis la trame relayée n° `from`.
func _guest_intents(from: int) -> Array:
    var out: Array = []
    for i in range(from, _relay.forwarded.size()):
        var f: Array = _relay.forwarded[i]
        if f[0] != "guest":
            continue
        var msg := Protocol.deserialize(String(f[1]))
        if Protocol.kind_of(msg) == Protocol.KIND_INTENT:
            out.append(Protocol.read_intent(msg)["intent"])
    return out

func _host_state() -> GameState:
    return MatchSession._session.host_state() if MatchSession.is_host() else _other._session.host_state()

# =============================================================================
# Partie réseau complète, UI côté INVITÉ (026, 027, 028, 029, 030, 035, 036)
# =============================================================================

func test_partie_reseau_ui_invite_code_minuscule_refus_contenu_desaccorde_evenements_relais_perdu():
    # --- L'hôte (instance pilotée) crée la room, avec un contenu plus riche.
    _other.boot(_host_db)
    var codes: Array = []
    var host_ended: Array = []
    var host_events: Array = []
    _other.room_created.connect(func(c): codes.append(c))
    _other.session_ended.connect(func(r): host_ended.append(r))
    _other.events_received.connect(func(evs): host_events.append_array(evs))
    _other.create_room(_relay.url())
    assert_true(_pump(func(): return not codes.is_empty()), "l'hôte reçoit son code de room")

    # --- 026 : l'invité tape le code en minuscules dans le VRAI lobby.
    var lobby := _new_lobby()
    lobby._url_input.text = _relay.url()
    lobby._code_input.text = "  %s " % String(codes[0]).to_lower()
    _find_button(lobby, "Rejoindre").pressed.emit()
    assert_true(_pump(func(): return MatchSession._session != null and _other._session != null),
        "026 : le code en minuscules apparie les deux joueurs")
    assert_eq(_relay.join_codes, [PairRelay.CODE], "026 : le code arrive au relais en majuscules")
    assert_eq(lobby._status.text, "Match démarré (invité)")
    assert_false(MatchSession.is_host())
    var shell: Control = await _shell_after_scene_change()
    if shell == null:
        return
    assert_true(_pump(func(): return shell._screen is PlanningScreen), "écran de planning monté chez l'invité")
    var screen: PlanningScreen = shell._screen

    # --- 030 : l'ordre de la table traverse le vrai fil en Array.
    var gview: Dictionary = MatchSession.view()
    assert_eq(typeof(gview.get("player_order")), TYPE_ARRAY, "030 : player_order est un Array chez l'invité")
    assert_eq(gview.get("player_order"), ["host", "guest"], "030 : ordre de la table intact")
    assert_eq(PlanningPresenter.opponent_ids(gview), ["host"])

    # --- 027 : refus puis action valide, par le trajet réseau de l'invité.
    MatchSession.submit(PlanningPresenter.add_ingredient("inexistant"))
    assert_true(_pump(func(): return screen._rejection.text != ""), "027 : le refus revient de l'hôte")
    assert_eq(screen._rejection.text, "Action refusée : ingrédient inconnu: inexistant")
    MatchSession._process(0.0)
    MatchSession._process(0.0)
    assert_ne(screen._rejection.text, "", "027 : le refus tient tant que l'état n'a pas bougé")
    var i_tomate := screen._catalog_ids.find("tomate")
    assert_gt(i_tomate, -1, "prérequis : tomate au catalogue de l'invité")
    screen._catalog.item_activated.emit(i_tomate)
    assert_true(_pump(func(): return (MatchSession.view()["you"]["ingredients"] as Array) == ["tomate"]),
        "027 : l'action valide passe par l'hôte")
    MatchSession._process(0.0)
    assert_eq(screen._rejection.text, "", "027 : l'état a avancé, le refus s'efface chez l'invité")

    # --- 028 : contenu désaccordé. L'hôte connaît « safran » et « flamber », pas l'invité.
    MatchSession.submit(PlanningPresenter.add_ingredient("safran"))
    MatchSession.submit(PlanningPresenter.add_ingredient("sucre"))
    MatchSession.submit(PlanningPresenter.add_action("flamber"))
    MatchSession.submit(PlanningPresenter.add_action("cuire"))
    var guest_p: PlayerState = _other._session.host_state().players["guest"]
    var dessine := func() -> bool:
        return (guest_p.ingredients.size() == 3 and guest_p.timeline.size() == 2
            and _items(screen._timeline).size() == 2 and _items(screen._chosen).size() == 3)
    assert_true(_pump(dessine),
        "028 : l'hôte a accepté, l'écran de l'invité a survécu et dessiné les lignes")
    assert_eq(guest_p.ingredients, ["tomate", "safran", "sucre"])
    assert_true(_items(screen._chosen)[1].begins_with(PlanningPresenter.unknown_label("safran")),
        "028 : libellé de repli à sa place, vu : %s" % str(_items(screen._chosen)))
    # Clic sur la ligne AFFICHÉE « Sucre », placée après l'inconnu : c'est sucre
    # que l'hôte doit viser. Sauter la ligne inconnue ferait viser safran.
    var i_sucre := _index_starting_with(screen._chosen, "Sucre")
    assert_eq(i_sucre, 2, "028 : la ligne inconnue n'est pas sautée")
    var i_cuire := _index_starting_with(screen._timeline, "2. Cuire")
    assert_eq(i_cuire, 1, "028 : timeline alignée, vu : %s" % str(_items(screen._timeline)))
    var n_fwd := _relay.forwarded.size()
    screen._chosen.item_activated.emit(i_sucre)
    screen._timeline.item_activated.emit(i_cuire)
    assert_true(_pump(func(): return _guest_intents(n_fwd).size() == 2), "les deux retraits partent sur le fil")
    var sent := _guest_intents(n_fwd)
    # Lu sur le fil : l'index envoyé désigne, dans l'état de l'hôte, le créneau cliqué.
    assert_eq(String(sent[0]["type"]), Intents.REMOVE_INGREDIENT)
    assert_eq(guest_p.ingredients[int(sent[0]["index"])], "sucre", "028 : le clic sur Sucre vise sucre chez l'hôte")
    assert_eq(String(sent[1]["type"]), Intents.REMOVE_ACTION)
    assert_eq(guest_p.timeline[int(sent[1]["index"])], "cuire", "028 : le clic sur Cuire vise cuire chez l'hôte")
    # NB : l'hôte refuse aujourd'hui TOUT retrait venu de l'invité (« forme: index
    # entier requis » : JSON rend l'index en flottant). Défaut antérieur au lot,
    # hors des critères des dix tickets : food-wars-039. On ne le fige pas ici.
    _spin(10)

    # --- 029 : événement tiré en planning, ordre de diffusion réel de NetSession.
    var hs: GameState = _other._session.host_state()
    hs.event_timer_left = 0.1
    _other._process(1.0)
    assert_true(_pump(func(): return _items(screen._events) == [LIGNE_RUMEUR]),
        "029 : l'invité voit l'annonce en planning, vu : %s" % str(_items(screen._events)))
    assert_true(host_events.any(func(e): return String(e.get("type", "")) == "event_fired"),
        "029 : l'hôte a reçu le même événement")
    _spin(30)
    assert_eq(_items(screen._events), [LIGNE_RUMEUR], "029 : pas de doublon aux frames suivantes")

    # --- 029 : événement sur le tick PLANNING → EXÉCUTION, reçu par le fil.
    hs.phase_time_left = 0.5
    hs.event_timer_left = 0.1
    _other._process(1.0)
    assert_true(_pump(func(): return shell._screen is ExecutionScreen), "bascule en exécution chez l'invité")
    assert_true(_pump(func(): return _items(shell._screen._events).size() > 0))
    assert_eq(_items(shell._screen._events), [LIGNE_RUMEUR],
        "029 : l'événement du dernier tick de planning suit l'invité sur l'écran d'exécution")
    # 028 côté exécution : « flamber » inconnu de l'invité, l'écran tient.
    assert_true(_label_texts(shell._screen).size() > 0)

    # --- 035 : le relais tombe, sockets OUVERTS des deux côtés.
    assert_eq((MatchSession._transport as WebSocketTransport)._peer.get_ready_state(), WebSocketPeer.STATE_OPEN,
        "prérequis : le socket de l'invité est ouvert")
    var guest_ended: Array = []
    MatchSession.session_ended.connect(func(r): guest_ended.append(r))
    _relay.stop()
    assert_true(_pump(func(): return shell.is_ended() and not host_ended.is_empty()),
        "035 : les deux côtés constatent la perte du relais")
    assert_eq(guest_ended, ["relay_lost"], "035 : invité, raison relay_lost (pas host_disconnected)")
    assert_eq(host_ended, ["relay_lost"], "035 : hôte, raison relay_lost (pas peer_lost)")
    var end_text := "\n".join(PackedStringArray(_label_texts(shell._screen)))
    assert_true(end_text.contains(RELAIS_PERDU), "035 : texte de fin chez l'invité, vu : %s" % end_text)
    assert_false(end_text.contains("30 s"), "035 : pas de fenêtre de 30 s fictive, vu : %s" % end_text)
    assert_eq(get_errors().filter(func(e): return not e.handled), [], "aucune erreur moteur sur toute la partie")

# =============================================================================
# Partie réseau complète, UI côté HÔTE, puis « Retour au menu » et nouvelle
# partie (027 aggravant, 029, 030, 031, 035)
# =============================================================================

func test_partie_reseau_ui_hote_puis_retour_au_menu_et_nouvelle_partie():
    _other.boot(_db)
    var guest_ended: Array = []
    _other.session_ended.connect(func(r): guest_ended.append(r))

    var lobby := _new_lobby()
    lobby._url_input.text = _relay.url()
    _find_button(lobby, "Créer une room").pressed.emit()
    assert_true(_pump(func(): return lobby._status.text.contains(PairRelay.CODE)),
        "le lobby de l'hôte affiche le code, vu : %s" % lobby._status.text)
    _other.join_room(PairRelay.CODE, _relay.url())
    assert_true(_pump(func(): return MatchSession._session != null and _other._session != null), "appariement")
    assert_true(MatchSession.is_host())
    var shell: Control = await _shell_after_scene_change()
    if shell == null:
        return
    assert_true(_pump(func(): return shell._screen is PlanningScreen))
    var screen: PlanningScreen = shell._screen

    # 030 : l'invité piloté reçoit l'ordre de la table par le fil.
    assert_true(_pump(func(): return not _other.view().is_empty()))
    assert_eq(_other.view().get("player_order"), ["host", "guest"], "030 : player_order chez l'invité")

    # 027 (aggravant) : l'INVITÉ se fait refuser, l'hôte innocent le voit…
    _other.submit(PlanningPresenter.add_ingredient("inexistant"))
    assert_true(_pump(func(): return screen._rejection.text != ""), "le refus de l'invité s'affiche chez l'hôte")
    # … puis l'invité joue un coup valide : l'état avance, l'hôte en est délivré.
    _other.submit(PlanningPresenter.add_ingredient("tomate"))
    assert_true(_pump(func(): return screen._rejection.text == ""),
        "027 : le refus de l'adversaire s'efface dès que l'état avance, vu : %s" % screen._rejection.text)

    # 029 côté hôte.
    _host_state().event_timer_left = 0.1
    MatchSession._process(1.0)
    assert_eq(_items(screen._events), [LIGNE_RUMEUR], "029 : l'hôte voit l'annonce en planning")

    # 035 : le relais tombe.
    var old_transport := weakref(MatchSession._transport)
    _relay.stop()
    assert_true(_pump(func(): return shell.is_ended() and not guest_ended.is_empty()), "perte du relais constatée")
    assert_eq(guest_ended, ["relay_lost"], "035 : invité, raison relay_lost")
    var end_text := "\n".join(PackedStringArray(_label_texts(shell._screen)))
    assert_true(end_text.contains(RELAIS_PERDU), "035 : texte de fin chez l'hôte, vu : %s" % end_text)

    # Retour au menu, puis nouvelle partie locale depuis le nouveau lobby.
    _find_button(shell._screen, "Retour au menu").pressed.emit()
    assert_null(MatchSession._transport, "Retour au menu a quitté la session")
    await get_tree().process_frame
    await get_tree().process_frame
    assert_null(old_transport.get_ref(), "031 : l'ancien socket du relais est relâché")
    assert_false(is_instance_valid(shell), "l'ancienne coquille est détruite")
    var lobby2 := get_tree().current_scene
    assert_not_null(lobby2)
    if lobby2 == null:
        return
    assert_eq(lobby2.scene_file_path, LOBBY_SCENE)
    _find_button(lobby2, "Partie locale (sans relais)").pressed.emit()
    await get_tree().process_frame
    await get_tree().process_frame
    var shell2 := get_tree().current_scene
    assert_eq(shell2.scene_file_path, MATCH_SCENE)
    MatchSession._process(0.0)
    assert_true(shell2._screen is PlanningScreen)
    assert_false(shell2.is_ended(), "la nouvelle partie n'hérite pas de la fin de la précédente")
    _host_state().event_timer_left = 0.1
    MatchSession._process(0.2)
    MatchSession._process(0.0)
    MatchSession._process(0.0)
    assert_eq(_items(shell2._screen._events), [LIGNE_RUMEUR],
        "029 : après Retour au menu, une nouvelle partie n'annonce l'événement qu'une fois")

# =============================================================================
# 030 — table à trois sur un transport qui passe par JSON
# =============================================================================

# Transport en mémoire dont chaque message traverse Protocol.serialize/deserialize,
# comme sur le fil : les clés de Dictionary y sont triées, l'ordre d'un Array tient.
class JsonPipe extends InMemoryTransport:
    func send(peer_id: String, msg: Dictionary) -> void:
        super.send(peer_id, Protocol.deserialize(Protocol.serialize(msg)))

func test_table_a_trois_l_invite_dernier_a_la_table_designe_la_meme_cible_que_le_coeur():
    var db := MatchContent.db()
    var h := JsonPipe.new()
    h.local_id = "zz"
    var m := JsonPipe.new()
    m.local_id = "mm"
    var a := JsonPipe.new()
    a.local_id = "aa"
    h._peers = {"mm": m, "aa": a}
    m._peers = {"zz": h}
    a._peers = {"zz": h}
    var state := GameCore.start_match(db, db.match_config, 9, ["zz", "mm", "aa"])
    var host := NetSession.create_host(db, state, h, "zz", ["mm", "aa"])
    var guest_aa := NetSession.create_guest(db, a, "aa", "zz")
    var _guest_mm := NetSession.create_guest(db, m, "mm", "zz")
    state.phase = GameState.Phase.EXECUTION
    # La cible du cœur pour « aa » est « zz » (premier de la table) ; « mm », premier
    # par l'alphabet, cuit. Le cœur refuse donc la carte liée à « cuire ».
    state.players["zz"].timeline = ["mixer"]
    state.players["zz"].exec_index = 0
    state.players["mm"].timeline = ["cuire"]
    state.players["mm"].exec_index = 0
    host.host_resync()
    var view: Dictionary = guest_aa.reconciler.current_view()
    assert_eq((view["opponents"] as Dictionary).keys(), ["mm", "zz"], "prémisse : JSON trie les clés")
    assert_eq(view.get("player_order"), ["zz", "mm", "aa"], "player_order intact après NetSession + JSON")
    assert_eq(PlanningPresenter.opponent_ids(view), ["zz", "mm"])
    var rows: Array = ExecutionPresenter.opponent_rows(db, view).map(func(r): return String(r["id"]))
    assert_eq(rows, ["zz", "mm"], "opponent_rows suit la table chez l'invité")
    var card: CardRes = db.cards["card_saboter"]
    var core := CardResolver.is_playable(state, "aa", card)
    assert_false(bool(core["ok"]), "prémisse : le cœur refuse")
    assert_eq(bool(PlanningPresenter.card_playable(view, card)["ok"]), false,
        "l'invité « aa » rend le verdict du cœur")
    # Symétrique : la cible de table cuit.
    state.players["zz"].timeline = ["cuire"]
    state.players["mm"].timeline = ["mixer"]
    host.host_resync()
    view = guest_aa.reconciler.current_view()
    assert_true(bool(CardResolver.is_playable(state, "aa", card)["ok"]))
    assert_true(bool(PlanningPresenter.card_playable(view, card)["ok"]), "symétrique : jouable des deux côtés")
    for t in [h, m, a]:
        (t as InMemoryTransport).close()
