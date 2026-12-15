extends GutTest

# Régression de food-wars-036 : `WebSocketTransport.poll()` n'était pas réentrant.
#
# La boucle `while _peer.get_available_packet_count() > 0: _dispatch(...)` émet ses
# signaux de manière synchrone. Un handler qui fermait le transport (comme
# `MatchSession._on_room_ready()` → `_refuse_without_content()` → `leave()`)
# passait `_peer` à null au milieu de la boucle, et la condition suivante levait
# « Nonexistent function 'get_available_packet_count' in base 'Nil' ».
#
# Les tests de 025 appelaient `_dispatch()` directement : ici, tout passe par la
# vraie boucle `poll()`, sur un vrai socket. Le relais scripté
# (tests/fixtures/scripted_relay.gd) accepte la connexion et envoie de vraies
# trames ; on les laisse s'accumuler dans la file du socket client (en sondant le
# peer natif, ce qui remplit la file sans rien dépiler) pour qu'un SEUL appel à
# `poll()` en ait plusieurs à dépiler — la configuration du défaut.

const BUDGET_MS := 3000

const ROOM_READY := '{"t":"room_ready","role":"host","seed":7,"opponent_id":"guest"}'
const SNAPSHOT_1 := '{"kind":"snapshot","view":{},"tick_id":1,"ack_seq":0}'
const SNAPSHOT_2 := '{"kind":"snapshot","view":{},"tick_id":2,"ack_seq":0}'

var _relays: Array = []
# Transports dont un handler se capture lui-même : cycle de références (le signal
# tient la lambda, la lambda tient le transport) à défaire après chaque test.
var _wired: Array = []

func after_each():
    for o in _wired:
        for sig in (o as Object).get_signal_list():
            for c in (o as Object).get_signal_connection_list(sig.name):
                (o as Object).disconnect(sig.name, c.callable)
        (o as ITransport).close()
    _wired.clear()
    for r in _relays:
        (r as ScriptedRelay).stop()
    _relays.clear()

# --- utilitaires ---

func _relay() -> ScriptedRelay:
    var r := ScriptedRelay.new()
    r.start()
    _relays.append(r)
    return r

# Ouvre `t` sur le relais et attend que la trame de contrôle (`create`) y arrive :
# la connexion est alors ouverte des deux côtés.
func _open(t: WebSocketTransport, relay: ScriptedRelay) -> bool:
    t.connect_create(relay.url())
    var start := Time.get_ticks_msec()
    while Time.get_ticks_msec() - start < BUDGET_MS:
        relay.pump()
        t.poll(0.016)
        if not relay.received.is_empty() and relay.is_open():
            return true
        OS.delay_msec(2)
    return false

# Envoie les trames et attend qu'elles soient TOUTES dans la file du socket
# client, sans en dépiler aucune : `WebSocketPeer.poll()` (le peer natif, pas le
# transport) ne fait que lire le fil.
func _queue(t: WebSocketTransport, relay: ScriptedRelay, frames: Array) -> bool:
    for f in frames:
        relay.send(f)
    var start := Time.get_ticks_msec()
    while Time.get_ticks_msec() - start < BUDGET_MS:
        t._peer.poll()
        if t._peer.get_available_packet_count() >= frames.size():
            return true
        OS.delay_msec(2)
    return false

# Transport ouvert sur un relais neuf, avec `frames` en attente dans sa file.
func _primed(frames: Array) -> WebSocketTransport:
    var t := WebSocketTransport.new()
    _wired.append(t)
    var relay := _relay()
    assert_true(_open(t, relay), "prérequis : connexion au relais scripté")
    assert_true(_queue(t, relay, frames), "prérequis : %d trames en file" % frames.size())
    return t

func _unexpected_errors() -> Array:
    return get_errors().filter(func(e): return not e.handled)

# =============================================================================
# Contre-épreuve : le banc met bien plusieurs paquets sous un seul poll()
# =============================================================================

func test_sans_fermeture_un_seul_poll_depile_toutes_les_trames():
    var t := _primed([ROOM_READY, SNAPSHOT_1, SNAPSHOT_2])
    var ready: Array = []
    var rx: Array = []
    t.room_ready.connect(func(_r, _s, opp): ready.append(opp))
    t.message_received.connect(func(_from, msg): rx.append(int(msg.get("tick_id", -1))))
    t.poll(0.016)
    assert_eq(ready, ["guest"])
    assert_eq(rx, [1, 2], "les trois trames sont dépilées par le même poll()")
    t.close()

# =============================================================================
# Un handler ferme le transport au milieu de la boucle de paquets
# =============================================================================

func test_room_ready_qui_ferme_le_transport_arrete_la_boucle_sans_erreur():
    var t := _primed([ROOM_READY, SNAPSHOT_1, SNAPSHOT_2])
    var ready: Array = []
    var connected: Array = []
    var rx: Array = []
    t.room_ready.connect(func(_r, _s, opp):
        ready.append(opp)
        t.close())
    t.peer_connected.connect(func(pid): connected.append(pid))
    t.message_received.connect(func(_from, msg): rx.append(msg))
    t.poll(0.016)
    assert_eq(_unexpected_errors(), [], "fermer depuis room_ready ne doit lever aucune erreur")
    assert_eq(ready, ["guest"])
    assert_eq(rx, [], "aucun paquet n'est dépilé après la fermeture")
    assert_eq(connected, [], "transport fermé : plus d'arrivée d'adversaire à annoncer")
    assert_null(t._peer)
    t.poll(0.016)   # transport inerte, toujours sondable
    assert_eq(_unexpected_errors(), [])

func test_message_received_qui_ferme_le_transport_arrete_la_boucle_sans_erreur():
    var t := _primed([ROOM_READY, SNAPSHOT_1, SNAPSHOT_2])
    var rx: Array = []
    t.message_received.connect(func(_from, msg):
        rx.append(int(msg.get("tick_id", -1)))
        t.close())
    t.poll(0.016)
    assert_eq(_unexpected_errors(), [], "fermer depuis message_received ne doit lever aucune erreur")
    assert_eq(rx, [1], "le second message n'est pas dépilé après la fermeture")
    assert_null(t._peer)

func test_relay_error_qui_ferme_le_transport_arrete_la_boucle_sans_erreur():
    var t := _primed(['{"t":"error","reason":"room_full"}', SNAPSHOT_1])
    var errs: Array = []
    var rx: Array = []
    t.relay_error.connect(func(reason):
        errs.append(reason)
        t.close())
    t.message_received.connect(func(_from, msg): rx.append(msg))
    t.poll(0.016)
    assert_eq(_unexpected_errors(), [], "fermer depuis relay_error ne doit lever aucune erreur")
    assert_eq(errs, ["room_full"])
    assert_eq(rx, [], "aucun paquet n'est dépilé après la fermeture")
    assert_null(t._peer)

func test_room_created_qui_ferme_le_transport_arrete_la_boucle_sans_erreur():
    var t := _primed(['{"t":"created","code":"WOK7"}', ROOM_READY])
    var codes: Array = []
    var ready: Array = []
    t.room_created.connect(func(c):
        codes.append(c)
        t.close())
    t.room_ready.connect(func(_r, _s, opp): ready.append(opp))
    t.poll(0.016)
    assert_eq(_unexpected_errors(), [])
    assert_eq(codes, ["WOK7"])
    assert_eq(ready, [], "room_ready n'est pas dépilé après la fermeture")

func test_peer_disconnected_qui_ferme_le_transport_arrete_la_boucle_sans_erreur():
    var t := _primed([ROOM_READY, '{"t":"room_closed"}', SNAPSHOT_1])
    var gone: Array = []
    var rx: Array = []
    t.peer_disconnected.connect(func(pid):
        gone.append(pid)
        t.close())
    t.message_received.connect(func(_from, msg): rx.append(msg))
    t.poll(0.016)
    assert_eq(_unexpected_errors(), [])
    assert_eq(gone, ["guest"])
    assert_eq(rx, [], "aucun paquet n'est dépilé après la fermeture")

# Fermer PUIS rouvrir depuis le handler : la boucle ne doit pas se mettre à
# dépiler le nouveau socket, ni l'écraser.
func test_handler_qui_rouvre_le_transport_garde_le_nouveau_socket():
    var t := _primed([ROOM_READY, SNAPSHOT_1])
    var other := _relay()
    var rx: Array = []
    t.room_ready.connect(func(_r, _s, _opp):
        t.close()
        t.connect_create(other.url()))
    t.message_received.connect(func(_from, msg): rx.append(msg))
    t.poll(0.016)
    assert_eq(_unexpected_errors(), [])
    assert_eq(rx, [], "le paquet de l'ancien socket n'est pas dépilé")
    assert_not_null(t._peer, "le socket rouvert par le handler est conservé")
    t.close()

# =============================================================================
# Branche STATE_CLOSED : un handler de transport_lost ferme (et rouvre)
# =============================================================================

func _poll_until_lost(t: WebSocketTransport, relay: ScriptedRelay, lost: Array) -> void:
    var start := Time.get_ticks_msec()
    while lost.is_empty() and Time.get_ticks_msec() - start < BUDGET_MS:
        relay.pump()
        t.poll(0.016)
        OS.delay_msec(2)

func _ready_transport() -> Array:
    var t := WebSocketTransport.new()
    _wired.append(t)
    var relay := _relay()
    assert_true(_open(t, relay), "prérequis : connexion au relais scripté")
    assert_true(_queue(t, relay, [ROOM_READY]), "prérequis : room_ready en file")
    t.poll(0.016)
    assert_true(t._ready, "prérequis : appariement reçu par poll()")
    return [t, relay]

func test_transport_lost_qui_ferme_le_transport_ne_leve_aucune_erreur():
    var w := _ready_transport()
    var t: WebSocketTransport = w[0]
    var relay: ScriptedRelay = w[1]
    var lost: Array = []
    t.transport_lost.connect(func():
        lost.append(true)
        t.close())
    relay.hang_up()
    _poll_until_lost(t, relay, lost)
    assert_eq(lost.size(), 1, "transport_lost émis une fois (food-wars-035)")
    assert_eq(_unexpected_errors(), [])
    assert_null(t._peer)
    t.poll(0.016)
    assert_eq(lost.size(), 1, "et pas une seconde fois")

func test_transport_lost_qui_rouvre_le_transport_garde_le_nouveau_socket():
    var w := _ready_transport()
    var t: WebSocketTransport = w[0]
    var relay: ScriptedRelay = w[1]
    var other := _relay()
    var lost: Array = []
    t.transport_lost.connect(func():
        lost.append(true)
        t.close()
        t.connect_create(other.url()))
    relay.hang_up()
    _poll_until_lost(t, relay, lost)
    assert_eq(lost.size(), 1)
    assert_eq(_unexpected_errors(), [])
    assert_not_null(t._peer, "poll() ne doit pas effacer le socket rouvert par le handler")
    t.close()

# =============================================================================
# Même motif ailleurs : InMemoryTransport et NetSession (pas de défaut, garde)
# =============================================================================

func test_in_memory_drop_dont_le_handler_ferme_les_deux_bouts_ne_leve_aucune_erreur():
    var pair := InMemoryTransport.pair("p0", "p1")
    var host: InMemoryTransport = pair[0]
    var guest: InMemoryTransport = pair[1]
    _wired.append_array(pair)
    var gone: Array = []
    host.peer_disconnected.connect(func(pid):
        gone.append(pid)
        host.close()
        guest.close())
    guest.drop()
    assert_eq(_unexpected_errors(), [])
    assert_eq(gone, ["p1"])

func test_net_session_dont_events_produced_ferme_le_transport_ne_leve_aucune_erreur():
    var db := MatchContent.db()
    var state := GameCore.start_match(db, db.match_config, 36, ["p0", "p1"])
    var pair := InMemoryTransport.pair("p0", "p1")
    _wired.append_array(pair)
    var host := NetSession.create_host(db, state, pair[0], "p0", ["p1"])
    var guest := NetSession.create_guest(db, pair[1], "p1", "p0")
    var host_events: Array = []
    var guest_rx: Array = []
    (pair[1] as InMemoryTransport).message_received.connect(func(_f, msg): guest_rx.append(msg))
    host.events_produced.connect(func(evs):
        host_events.append(evs)
        (pair[0] as InMemoryTransport).close())
    host.host_apply_local({"type": Intents.SET_READY, "ready": true})
    assert_eq(_unexpected_errors(), [])
    assert_eq(host_events.size(), 1)
    assert_eq(guest_rx, [], "transport fermé avant la diffusion : l'invité ne reçoit rien")
    assert_not_null(guest)
    (pair[1] as InMemoryTransport).close()
