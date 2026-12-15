extends GutTest

# Garde-fou de food-wars-033 : le socket que le banc de test sonde ne doit pas se
# fermer de lui-même.
#
# Six tests de pause et de verrou passaient sous Windows et échouaient sous
# Linux : leur session réseau visait un port fermé, et `MatchSession._process()`
# sondait ce socket. Le refus de connexion — immédiat sous Linux — devenait un
# `transport_lost` (`peer_disconnected` avant food-wars-035), puis un
# `session_ended("relay_lost")`, puis le verrou de fin que ces tests vérifiaient
# justement absent. Ils mesuraient la vitesse du refus TCP du système, pas la
# pause.
#
# Ces tests vérifient la PROPRIÉTÉ dont dépend le banc (tests/fixtures/
# silent_relay.gd), indépendamment des tests qui s'en servent : si un jour le
# relais muet cessait de retenir le socket, ce fichier tomberait en premier, avec
# un message qui dit pourquoi, plutôt que six tests de pause « en panne ».

const MATCH_SESSION_SCRIPT := "res://presentation/match_session.gd"
const DEAD_URL := "ws://127.0.0.1:9"

# Assez de frames et assez de temps réel pour qu'un refus de connexion ait eu
# lieu là où il est rapide. Le temps réel compte : c'est lui, pas le nombre de
# frames, qui fait avancer la connexion TCP.
const TICKS := 60
const TICK_WALL_MS := 5

var _relay: SilentRelay = null

func before_each():
    _relay = SilentRelay.new()
    _relay.start()

func after_each():
    _relay.stop()

func _record(ms: Node) -> Array:
    var ended: Array = []
    ms.session_ended.connect(func(r: String): ended.append(r))
    return ended

# Ouvre une session hôte sur `url` comme le fait `_networked_shell()`, puis la
# fait tourner. Rend les raisons de fin observées.
func _run_hosted_session(ms: Node, url: String) -> Array:
    ms.boot(MatchContent.db())
    var ended := _record(ms)
    ms.create_room(url)
    ms._transport._dispatch('{"t":"room_ready","role":"host","seed":4242,"opponent_id":"guest"}')
    for i in TICKS:
        OS.delay_msec(TICK_WALL_MS)
        ms._process(0.016)
    return ended

func test_le_relais_muet_retient_le_socket_en_connexion_au_fil_des_frames():
    var t := WebSocketTransport.new()
    t.connect_create(_relay.url())
    for i in TICKS:
        OS.delay_msec(TICK_WALL_MS)
        t.poll(0.016)
        assert_not_null(t._peer, "le socket ne doit jamais être constaté fermé (frame %d)" % i)
        if t._peer == null:
            return
    assert_eq(t._peer.get_ready_state(), WebSocketPeer.STATE_CONNECTING,
        "le socket du banc reste en connexion : ni ouvert, ni fermé")
    assert_true(_relay.has_pending_client(),
        "le socket a bien atteint le relais muet, pas un autre service")
    t.close()

func test_une_session_ouverte_sur_le_relais_muet_ne_se_termine_pas_d_elle_meme():
    var ms = load(MATCH_SESSION_SCRIPT).new()
    autofree(ms)
    var ended := _run_hosted_session(ms, _relay.url())
    assert_eq(ended, [], "aucune fin de session ne doit venir du socket du banc")
    assert_not_null(ms._session, "la session réseau est toujours là")
    assert_eq((ms._transport as WebSocketTransport)._peer.get_ready_state(),
        WebSocketPeer.STATE_CONNECTING, "…et son socket aussi")
    ms.leave()

func test_contre_epreuve_le_port_ferme_met_fin_a_la_session_la_ou_le_refus_est_rapide():
    # La même mesure, sur l'ancienne URL : elle doit savoir échouer. Le délai de
    # refus dépend du système — c'est tout le problème — donc l'assertion n'est
    # tenue que là où il est connu pour être immédiat.
    if OS.get_name() != "Linux":
        pending("refus de connexion lent hors Linux : contre-épreuve non concluante ici")
        return
    var ms = load(MATCH_SESSION_SCRIPT).new()
    autofree(ms)
    var ended := _run_hosted_session(ms, DEAD_URL)
    assert_eq(ended, ["relay_lost"],
        "sur un port fermé, le sondage du socket clôt la session : c'est ce que le relais muet évite")
    ms.leave()
