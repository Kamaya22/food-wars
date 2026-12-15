extends GutTest

# Régression de food-wars-035 : la perte de NOTRE lien au relais n'est pas le
# départ de l'adversaire.
#
# Quand le socket local vers le relais se fermait après l'appariement,
# `WebSocketTransport.poll()` émettait `peer_disconnected(opponent_id)` — le signal
# du départ de l'ADVERSAIRE. L'hôte en faisait `session_aborted("peer_lost")`,
# affiché « L'adversaire ne s'est pas reconnecté dans la fenêtre de 30 s. » dès la
# première frame, sans aucune fenêtre ; l'invité en faisait « L'hôte a quitté la
# partie. ». Les deux mentaient.
#
# Le socket est fermé pour de vrai : vrai `WebSocketTransport`, retenu en
# connexion par le relais muet (tests/fixtures/silent_relay.gd), puis lâché par
# `SilentRelay.stop()`. Les départs authentiques de l'adversaire (trames du relais,
# `InMemoryTransport.drop()`) gardent leur raison et leur message.

const MATCH_SCENE := "res://presentation/scenes/match.tscn"

const RELAY_MSG := "Connexion au relais perdue"
const WINDOW_MSG := "ne s'est pas reconnecté dans la fenêtre de 30 s"
const HOST_LEFT_MSG := "L'hôte a quitté la partie"

# Budget de temps réel pour que le socket constate la fermeture du relais.
const CLOSE_BUDGET_MS := 3000

var _relay: SilentRelay = null
var _prod_db: ContentDB = null
var _db: ContentDB = null

func before_all():
    _prod_db = MatchSession.db()
    _db = MatchContent.db()
    MatchSession.boot(_db)

func after_all():
    MatchSession.leave()
    MatchSession.boot(_prod_db)

func before_each():
    _relay = SilentRelay.new()
    _relay.start()

func after_each():
    MatchSession.leave()
    if _relay != null:
        _relay.stop()     # après leave() : le socket client tombe avec le relais
        _relay = null

# --- utilitaires ---

func _transport() -> WebSocketTransport:
    return MatchSession._transport as WebSocketTransport

func _label_texts(root: Node, out: Array = []) -> Array:
    for c in root.get_children():
        if c is Label:
            out.append((c as Label).text)
        _label_texts(c, out)
    return out

func _end_text(shell: Control) -> String:
    return "\n".join(PackedStringArray(_label_texts(shell._screen)))

# Ouvre une vraie session réseau sur le relais muet, injecte `room_ready`, et
# monte la coquille de match. Rend [coquille, raisons de fin observées].
func _networked_shell(role: String) -> Array:
    var ended: Array = []
    MatchSession.session_ended.connect(func(r: String): ended.append(r), CONNECT_ONE_SHOT)
    if role == "host":
        MatchSession.create_room(_relay.url())
    else:
        MatchSession.join_room("WOK7", _relay.url())
    var opponent := "guest" if role == "host" else "host"
    _transport()._dispatch('{"t":"room_ready","role":"%s","seed":4242,"opponent_id":"%s"}'
        % [role, opponent])
    var shell: Control = load(MATCH_SCENE).instantiate()
    add_child_autofree(shell)
    return [shell, ended]

# Arrête le relais puis fait tourner la boucle de frame de MatchSession jusqu'à la
# fin de session (ou l'épuisement du budget).
func _stop_relay_and_run(ended: Array) -> void:
    for i in 10:
        MatchSession._process(0.016)
    assert_eq(ended, [], "prérequis : relais vivant, aucune fin de session")
    _relay.stop()
    _relay = null
    var start := Time.get_ticks_msec()
    while ended.is_empty() and Time.get_ticks_msec() - start < CLOSE_BUDGET_MS:
        OS.delay_msec(5)
        MatchSession._process(0.016)

# Sonde un transport nu jusqu'à ce que son socket tombe. Vrai si tombé.
func _poll_until_closed(t: WebSocketTransport) -> bool:
    var start := Time.get_ticks_msec()
    while Time.get_ticks_msec() - start < CLOSE_BUDGET_MS:
        t.poll(0.016)
        if t._peer == null:
            return true
        OS.delay_msec(5)
    return false

func _skip_unless_linux() -> bool:
    if OS.get_name() != "Linux":
        pending("la fermeture d'une connexion en file d'attente dépend du système")
        return true
    return false

# =============================================================================
# Transport : la fermeture du socket local est un signal à part
# =============================================================================

func test_la_fermeture_du_socket_apres_appariement_emet_transport_lost_et_pas_peer_disconnected():
    var t := WebSocketTransport.new()
    var lost: Array = []
    var gone: Array = []
    t.transport_lost.connect(func(): lost.append(true))
    t.peer_disconnected.connect(func(pid): gone.append(pid))
    t.connect_create(_relay.url())
    t._dispatch('{"t":"room_ready","role":"host","seed":1,"opponent_id":"guest"}')
    _relay.stop()
    _relay = null
    assert_true(_poll_until_closed(t), "prérequis : le relais arrêté fait tomber le socket")
    assert_eq(lost.size(), 1, "notre lien au relais est perdu : transport_lost, une fois")
    assert_eq(gone, [], "l'adversaire n'est pas parti : pas de peer_disconnected")
    t.close()

func test_la_fermeture_du_socket_avant_appariement_n_annonce_rien():
    # Pas de partie, pas de session à clore : comportement inchangé.
    var t := WebSocketTransport.new()
    var lost: Array = []
    t.transport_lost.connect(func(): lost.append(true))
    t.connect_create(_relay.url())
    _relay.stop()
    _relay = null
    assert_true(_poll_until_closed(t), "prérequis : le relais arrêté fait tomber le socket")
    assert_eq(lost, [], "avant room_ready, aucune perte de lien n'est annoncée")
    t.close()

func test_room_closed_reste_un_depart_de_l_adversaire_au_niveau_transport():
    var t := WebSocketTransport.new()
    var lost: Array = []
    var gone: Array = []
    t.transport_lost.connect(func(): lost.append(true))
    t.peer_disconnected.connect(func(pid): gone.append(pid))
    t._dispatch('{"t":"room_ready","role":"host","seed":1,"opponent_id":"guest"}')
    t._dispatch('{"t":"room_closed"}')
    assert_eq(gone, ["guest"])
    assert_eq(lost, [], "room_closed vient du relais, qui est donc toujours joignable")

# =============================================================================
# Bout en bout : coquille de match, vrai socket qui se ferme
# =============================================================================

func test_hote_socket_ferme_apres_room_ready_affiche_la_perte_du_relais():
    if _skip_unless_linux():
        return
    var r := _networked_shell("host")
    var shell: Control = r[0]
    var ended: Array = r[1]
    _stop_relay_and_run(ended)
    assert_eq(ended, ["relay_lost"], "hôte : notre socket tombé → relay_lost, pas peer_lost")
    assert_true(shell.is_ended(), "la coquille doit se déclarer terminée")
    var text := _end_text(shell)
    assert_true(text.contains(RELAY_MSG), "l'écran de fin doit parler du relais, vu : %s" % text)
    assert_false(text.contains(WINDOW_MSG),
        "aucune fenêtre de 30 s n'a eu lieu, vu : %s" % text)

func test_invite_socket_ferme_apres_room_ready_affiche_la_perte_du_relais():
    if _skip_unless_linux():
        return
    var r := _networked_shell("guest")
    var shell: Control = r[0]
    var ended: Array = r[1]
    _stop_relay_and_run(ended)
    assert_eq(ended, ["relay_lost"],
        "invité : notre socket tombé → relay_lost, pas host_disconnected")
    assert_true(shell.is_ended(), "la coquille doit se déclarer terminée")
    var text := _end_text(shell)
    assert_true(text.contains(RELAY_MSG), "l'écran de fin doit parler du relais, vu : %s" % text)
    assert_false(text.contains(HOST_LEFT_MSG),
        "l'hôte n'a rien quitté, vu : %s" % text)

func test_room_closed_garde_le_message_de_la_fenetre_de_30_s():
    var r := _networked_shell("host")
    var shell: Control = r[0]
    var ended: Array = r[1]
    _transport()._dispatch('{"t":"room_closed"}')
    assert_eq(ended, ["peer_lost"], "expiration annoncée par le relais : peer_lost inchangé")
    var text := _end_text(shell)
    assert_true(text.contains(WINDOW_MSG), "message de la fenêtre de 30 s attendu, vu : %s" % text)
    assert_false(text.contains(RELAY_MSG), "le relais répond encore, vu : %s" % text)

func test_host_left_garde_le_message_du_depart_de_l_hote():
    var r := _networked_shell("guest")
    var shell: Control = r[0]
    var ended: Array = r[1]
    _transport()._dispatch('{"t":"host_left"}')
    assert_eq(ended, ["host_disconnected"])
    var text := _end_text(shell)
    assert_true(text.contains(HOST_LEFT_MSG), "message du départ de l'hôte attendu, vu : %s" % text)

func test_peer_left_reste_une_pause_et_pas_une_fin():
    var r := _networked_shell("host")
    var shell: Control = r[0]
    var ended: Array = r[1]
    _transport()._dispatch('{"t":"peer_left"}')
    assert_eq(ended, [], "peer_left ouvre la fenêtre de 30 s, il ne clôt rien")
    assert_false(shell.is_ended())

# =============================================================================
# NetSession : raisons terminales, transport en mémoire
# =============================================================================

func _in_memory_sessions() -> Dictionary:
    var state := GameCore.start_match(_db, _db.match_config, 2024, ["p0", "p1"])
    var pair := InMemoryTransport.pair("p0", "p1")
    var host := NetSession.create_host(_db, state, pair[0], "p0", ["p1"])
    var guest := NetSession.create_guest(_db, pair[1], "p1", "p0")
    var out := {"host": host, "guest": guest, "pair": pair,
        "host_reasons": [], "guest_reasons": []}
    host.session_aborted.connect(func(x): out.host_reasons.append(x))
    guest.session_aborted.connect(func(x): out.guest_reasons.append(x))
    return out

func test_drop_de_l_invite_reste_peer_lost_cote_hote():
    var w := _in_memory_sessions()
    (w.pair[1] as InMemoryTransport).drop()
    assert_eq(w.host_reasons, ["peer_lost"])
    assert_eq(w.guest_reasons, [], "celui qui part n'est pas prévenu de son propre départ")
    (w.pair[0] as InMemoryTransport).close()

func test_drop_de_l_hote_reste_host_disconnected_cote_invite():
    var w := _in_memory_sessions()
    (w.pair[0] as InMemoryTransport).drop()
    assert_eq(w.guest_reasons, ["host_disconnected"])
    assert_eq(w.host_reasons, [])
    (w.pair[1] as InMemoryTransport).close()

func test_perte_du_transport_donne_relay_lost_pour_les_deux_roles():
    var w := _in_memory_sessions()
    (w.pair[0] as InMemoryTransport).emit_transport_lost()
    (w.pair[1] as InMemoryTransport).emit_transport_lost()
    assert_eq(w.host_reasons, ["relay_lost"])
    assert_eq(w.guest_reasons, ["relay_lost"])
    (w.pair[0] as InMemoryTransport).close()
