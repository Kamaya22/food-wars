extends GutTest

# Vérification IVVQ groupée du lot backlog 2026-12-15 — trous de couverture
# relevés en revue, ticket par ticket. L'intégration (partie réseau complète,
# hôte + invité) est dans test_verification_lot_2026_12_15_integration.gd.
#
#   035  les tests du correctif ferment un socket en CONNECTING (relais muet) ;
#        ici, le socket est OUVERT et l'appariement est arrivé par la vraie
#        boucle poll() avant que le relais ne raccroche.
#   036  le test « handler qui rouvre » passait aussi sans le correctif ; celui-ci
#        discrimine (aucun peer_connected après fermeture/réouverture, ancien
#        socket abandonné).

const MATCH_SCENE := "res://presentation/scenes/match.tscn"
const BUDGET_MS := 3000
const RELAIS_PERDU := "Connexion au relais perdue."
const ROOM_READY_HOST := '{"t":"room_ready","role":"host","seed":7,"opponent_id":"guest"}'
const ROOM_READY_GUEST := '{"t":"room_ready","role":"guest","seed":7,"opponent_id":"host"}'
const SNAPSHOT_1 := '{"kind":"snapshot","view":{},"tick_id":1,"ack_seq":0}'

var _prod_db: ContentDB = null
var _relays: Array = []
var _wired: Array = []

func before_all():
    _prod_db = MatchSession.db()

func after_all():
    MatchSession.boot(_prod_db)

func before_each():
    MatchSession.boot(MatchContent.db())

func after_each():
    MatchSession.leave()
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

func _label_texts(root: Node, out: Array = []) -> Array:
    for c in root.get_children():
        if c is Label:
            out.append((c as Label).text)
        _label_texts(c, out)
    return out

func _until(cond: Callable, relay: ScriptedRelay) -> bool:
    var start := Time.get_ticks_msec()
    while Time.get_ticks_msec() - start < BUDGET_MS:
        relay.pump()
        MatchSession._process(0.0)
        if cond.call():
            return true
        OS.delay_msec(2)
    return false

# =============================================================================
# 035 — socket OUVERT, appariement par poll(), puis le relais raccroche
# =============================================================================

func _relay_hangs_up_on(role: String) -> void:
    var relay := _relay()
    var ended: Array = []
    MatchSession.session_ended.connect(func(r): ended.append(r))
    if role == "host":
        MatchSession.create_room(relay.url())
    else:
        MatchSession.join_room("WOK7", relay.url())
    assert_true(_until(func(): return relay.is_open() and not relay.received.is_empty(), relay),
        "prérequis : la trame de contrôle est arrivée au relais")
    var shell: Control = (load(MATCH_SCENE) as PackedScene).instantiate()
    add_child_autofree(shell)
    relay.send(ROOM_READY_HOST if role == "host" else ROOM_READY_GUEST)
    if role == "guest":
        # Ce que l'hôte enverrait : un vrai snapshot de sa vue pour l'invité.
        var db := MatchSession.db()
        var st := GameCore.start_match(db, db.match_config, 7, ["host", "guest"])
        relay.send(Protocol.serialize(Protocol.build_snapshot(GameCore.get_view(db, st, "guest"), 1, 0)))
    assert_true(_until(func(): return shell._screen is PlanningScreen, relay),
        "appariement livré par poll(), écran de planning monté")
    var t := MatchSession._transport as WebSocketTransport
    assert_eq(t._peer.get_ready_state(), WebSocketPeer.STATE_OPEN, "le socket est OUVERT")
    relay.hang_up()
    assert_true(_until(func(): return shell.is_ended(), relay), "la coquille constate la fin")
    assert_eq(ended, ["relay_lost"], "%s : raison relay_lost" % role)
    var text := "\n".join(PackedStringArray(_label_texts(shell._screen)))
    assert_true(text.contains(RELAIS_PERDU), "%s : texte affiché, vu : %s" % [role, text])
    assert_false(text.contains("30 s"), "%s : pas de fenêtre fictive, vu : %s" % [role, text])
    assert_false(text.contains("L'hôte a quitté"), "%s : pas de faux départ de l'hôte, vu : %s" % [role, text])

func test_035_hote_le_relais_raccroche_un_socket_ouvert():
    _relay_hangs_up_on("host")

func test_035_invite_le_relais_raccroche_un_socket_ouvert():
    _relay_hangs_up_on("guest")

# =============================================================================
# 036 — handler de room_ready qui ferme puis rouvre : test discriminant
# =============================================================================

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

func test_036_room_ready_qui_ferme_et_rouvre_n_annonce_aucun_adversaire_et_abandonne_l_ancien_socket():
    var t := WebSocketTransport.new()
    _wired.append(t)
    var relay := _relay()
    var other := _relay()
    assert_true(_open(t, relay), "prérequis : connexion")
    assert_true(_queue(t, relay, [ROOM_READY_HOST, SNAPSHOT_1]), "prérequis : deux trames en file")
    var old_peer := t._peer
    var connected: Array = []
    var rx: Array = []
    var reopened: Array = []
    t.room_ready.connect(func(_r, _s, _o):
        t.close()
        t.connect_create(other.url())
        reopened.append(t._peer))
    t.peer_connected.connect(func(pid): connected.append(pid))
    t.message_received.connect(func(_f, m): rx.append(m))
    t.poll(0.016)
    assert_eq(get_errors().filter(func(e): return not e.handled), [], "aucune erreur")
    assert_eq(reopened.size(), 1)
    assert_eq(connected, [],
        "aucun peer_connected : l'appariement de l'ancien socket est caduc (sans le correctif : [\"guest\"])")
    assert_eq(rx, [], "le snapshot en file sur l'ancien socket n'est pas dépilé")
    assert_true(t._peer == reopened[0] and t._peer != old_peer, "le socket rouvert est conservé")
    assert_false(t._ready, "le transport rouvert n'est pas apparié")
    # Le nouveau socket est bien vivant : sa propre trame de contrôle part.
    var start := Time.get_ticks_msec()
    while other.received.is_empty() and Time.get_ticks_msec() - start < BUDGET_MS:
        other.pump()
        t.poll(0.016)
        OS.delay_msec(2)
    assert_eq(other.received, ['{"t":"create"}'], "le socket rouvert fonctionne")
