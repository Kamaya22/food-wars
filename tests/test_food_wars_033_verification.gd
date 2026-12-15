extends GutTest

# Vérification de food-wars-033 (relais muet du banc de test).
#
# Le correctif remplace, dans les helpers `_networked_shell()`, le port mort
# `ws://127.0.0.1:9` par `SilentRelay` (tests/fixtures/silent_relay.gd). Ce fichier
# vérifie ce que le garde-fou du correctif (test_food_wars_033_relais_muet.gd) ne
# couvre pas :
#
#   A. la contre-épreuve « relais arrêté en cours de test » : c'est bien le relais,
#      et lui seul, qui retient le socket — l'arrêter le fait tomber, et la session
#      se termine par le chemin de production habituel ;
#   B. l'hygiène des ressources : un relais arrêté libère son port, ne laisse aucun
#      descripteur ouvert, et des centaines de cycles start/stop ne fuient pas ;
#   C. la file d'attente du `TCPServer` : saturée par bien plus de clients qu'un
#      test n'en ouvre, elle ne fait toujours fermer aucun socket ;
#   D. la durée : en temps réel (pas seulement en nombre de frames), le socket ne
#      bascule pas en fermé — pas de délai de poignée de main côté client ;
#   E. le critère 3 du ticket, en statique : aucun test de `tests/` ne sonde
#      (`_process`/`poll`) une session ouverte sur `DEAD_URL` après `room_ready`.

const MATCH_SESSION_SCRIPT := "res://presentation/match_session.gd"
const MATCH_SCENE := "res://presentation/scenes/match.tscn"
const TESTS_DIR := "res://tests"
const THIS_FILE := "test_food_wars_033_verification.gd"

var _relay: SilentRelay = null
var _prod_db: ContentDB = null

func before_all():
    _prod_db = MatchSession.db()

func after_all():
    MatchSession.leave()
    MatchSession.boot(_prod_db)

func before_each():
    _relay = SilentRelay.new()
    _relay.start()

func after_each():
    if _relay != null:
        _relay.stop()

# Sonde un transport jusqu'à ce que son socket tombe (`_peer == null`) ou que le
# budget de temps réel soit épuisé. Rend le nombre de sondages effectués, ou -1 si
# le socket a tenu.
func _poll_until_closed(t: WebSocketTransport, budget_ms: int) -> int:
    var start := Time.get_ticks_msec()
    var n := 0
    while Time.get_ticks_msec() - start < budget_ms:
        t.poll(0.016)
        n += 1
        if t._peer == null:
            return n
        OS.delay_msec(5)
    return -1

func _open_fd_count() -> int:
    var d := DirAccess.open("/proc/self/fd")
    if d == null:
        return -1
    return d.get_files().size() + d.get_directories().size()

# =============================================================================
# A. Contre-épreuve : arrêter le relais fait tomber le socket
# =============================================================================

func test_A_arreter_le_relais_en_cours_de_test_ferme_le_socket_client():
    var t := WebSocketTransport.new()
    t.connect_create(_relay.url())
    assert_eq(_poll_until_closed(t, 200), -1, "prérequis : le relais vivant retient le socket")
    _relay.stop()
    _relay = null
    assert_ne(_poll_until_closed(t, 3000), -1,
        "relais arrêté : le socket doit tomber — c'est bien le relais qui le retenait")
    t.close()

func test_A_relais_arrete_en_pleine_partie_la_session_se_termine_par_le_chemin_de_production():
    if OS.get_name() != "Linux":
        pending("la fermeture d'une connexion en file d'attente dépend du système")
        return
    var ms = load(MATCH_SESSION_SCRIPT).new()
    autofree(ms)
    ms.boot(MatchContent.db())
    var ended: Array = []
    ms.session_ended.connect(func(r: String): ended.append(r))
    ms.create_room(_relay.url())
    ms._transport._dispatch('{"t":"room_ready","role":"host","seed":4242,"opponent_id":"guest"}')
    for i in 20:
        ms._process(0.016)
    assert_eq(ended, [], "prérequis : relais vivant, aucune fin de session")

    _relay.stop()
    _relay = null
    var start := Time.get_ticks_msec()
    while ended.is_empty() and Time.get_ticks_msec() - start < 3000:
        OS.delay_msec(5)
        ms._process(0.016)
    assert_eq(ended, ["peer_lost"],
        "socket tombé après room_ready → peer_disconnected → session_ended(peer_lost), "
        + "exactement l'enchaînement que le port mort provoquait trop tôt")
    ms.leave()

# =============================================================================
# B. Hygiène : port libéré, descripteurs refermés, pas de fuite sur la durée
# =============================================================================

func test_B_un_relais_arrete_libere_son_port():
    var port := int(_relay.url().get_slice(":", 2))
    var t := WebSocketTransport.new()
    t.connect_create(_relay.url())
    _poll_until_closed(t, 50)
    t.close()
    _relay.stop()
    _relay = null

    var again := TCPServer.new()
    assert_eq(again.listen(port, SilentRelay.HOST), OK,
        "le port %d doit être réutilisable dès l'arrêt du relais" % port)
    again.stop()

func test_B_un_relais_arrete_n_ecoute_plus():
    if OS.get_name() != "Linux":
        pending("délai de refus de connexion inconnu hors Linux")
        return
    var url := _relay.url()
    _relay.stop()
    _relay = null
    var t := WebSocketTransport.new()
    t.connect_create(url)
    assert_ne(_poll_until_closed(t, 2000), -1,
        "plus personne n'écoute : la connexion doit être refusée, pas retenue")
    t.close()

func test_B_cent_cycles_de_relais_ne_fuient_aucun_descripteur():
    if _open_fd_count() < 0:
        pending("/proc/self/fd indisponible : décompte des descripteurs impossible")
        return
    _relay.stop()
    _relay = null
    var before := _open_fd_count()
    var ports := {}
    for i in 100:
        var r := SilentRelay.new()
        r.start()
        ports[r.url()] = true
        var t := WebSocketTransport.new()
        t.connect_create(r.url())
        for k in 3:
            t.poll(0.016)
        assert_not_null(t._peer, "cycle %d : le socket tient tant que le relais vit" % i)
        t.close()
        r.stop()
    var after := _open_fd_count()
    assert_lte(after - before, 2,
        "100 cycles relais + client ne doivent laisser aucun descripteur ouvert "
        + "(avant %d, après %d)" % [before, after])
    assert_gt(ports.size(), 1, "chaque relais prend un port choisi par le système")

# =============================================================================
# C. File d'attente du TCPServer saturée
# =============================================================================

func test_C_bien_plus_de_clients_que_la_file_n_en_tient_aucun_socket_ne_tombe():
    # Un test ouvre au plus deux sessions sur son relais ; on en ouvre 32 pour
    # dépasser toute file d'attente d'écoute raisonnable. Au-delà de la file, le
    # noyau ignore les SYN au lieu de refuser : le client reste en connexion.
    var clients: Array = []
    for i in 32:
        var t := WebSocketTransport.new()
        t.connect_create(_relay.url())
        clients.append(t)
    var start := Time.get_ticks_msec()
    while Time.get_ticks_msec() - start < 500:
        for t in clients:
            (t as WebSocketTransport).poll(0.016)
        OS.delay_msec(10)
    var closed := 0
    for t in clients:
        if (t as WebSocketTransport)._peer == null:
            closed += 1
        elif (t as WebSocketTransport)._peer.get_ready_state() != WebSocketPeer.STATE_CONNECTING:
            closed += 1
    assert_eq(closed, 0, "aucun des 32 sockets ne doit quitter STATE_CONNECTING")
    for t in clients:
        (t as WebSocketTransport).close()

# =============================================================================
# D. Durée réelle : pas de délai de poignée de main qui finirait par fermer
# =============================================================================

func test_D_le_socket_tient_deux_secondes_de_temps_reel_sous_sondage_continu():
    var t := WebSocketTransport.new()
    t.connect_create(_relay.url())
    assert_eq(_poll_until_closed(t, 2000), -1,
        "2 s de sondage réel : le socket du banc ne doit jamais tomber de lui-même")
    assert_eq(t._peer.get_ready_state(), WebSocketPeer.STATE_CONNECTING)
    t.close()

func test_D_la_coquille_de_match_sur_le_relais_survit_a_de_nombreux_ticks():
    # Le chemin des six tests, poussé bien au-delà de leurs 20 ticks au plus, avec
    # du temps réel entre les sondages.
    MatchSession.boot(MatchContent.db())
    MatchSession.create_room(_relay.url())
    MatchSession._transport._dispatch(
        '{"t":"room_ready","role":"host","seed":4242,"opponent_id":"guest"}')
    var shell: Control = load(MATCH_SCENE).instantiate()
    add_child_autofree(shell)
    for i in 300:
        if i % 10 == 0:
            OS.delay_msec(5)
        MatchSession._process(0.016)
    assert_false(shell.is_ended(), "300 ticks sur le relais muet : aucun verrou de fin")
    assert_not_null(MatchSession._session, "la session est toujours là")
    MatchSession.leave()

# =============================================================================
# E. Critère 3 en statique : aucun test ne sonde DEAD_URL après room_ready
# =============================================================================

# Découpe un source GDScript en fonctions de premier niveau : nom → corps.
func _functions(src: String) -> Dictionary:
    var out := {}
    var name := ""
    var body := PackedStringArray()
    for line in src.split("\n"):
        if line.begins_with("func "):
            if name != "":
                out[name] = "\n".join(body)
            name = line.substr(5).get_slice("(", 0).strip_edges()
            body = PackedStringArray()
        elif name != "" and line != "" and not line.begins_with(" ") and not line.begins_with("\t"):
            out[name] = "\n".join(body)
            name = ""
        elif name != "":
            body.append(line)
    if name != "":
        out[name] = "\n".join(body)
    return out

# Une fonction est fautive si elle ouvre une session sur DEAD_URL, injecte
# room_ready, puis sonde (`_process(` ou `.poll(`) après cette injection — sauf si,
# entre les deux, elle a établi que le transport n'existe plus
# (`assert_null(…_transport…)`) : `_process()` sort alors avant tout sondage.
func _probes_dead_socket_after_ready(body: String) -> bool:
    if not body.contains("DEAD_URL"):
        return false
    var ready_at := body.find("room_ready")
    if ready_at < 0:
        return false
    var rest := body.substr(ready_at)
    var probe_at := -1
    for needle in ["_process(", ".poll("]:
        var at := rest.find(needle)
        if at >= 0 and (probe_at < 0 or at < probe_at):
            probe_at = at
    if probe_at < 0:
        return false
    var released := RegEx.create_from_string("assert_null\\(\\s*[\\w.]*_transport\\b")
    return released.search(rest.substr(0, probe_at)) == null

func _offenders() -> Array:
    var found: Array = []
    for f in DirAccess.get_files_at(TESTS_DIR):
        if not f.ends_with(".gd") or f == THIS_FILE:
            continue
        var src := FileAccess.get_file_as_string(TESTS_DIR + "/" + f)
        var funcs := _functions(src)
        for fn in funcs:
            if _probes_dead_socket_after_ready(String(funcs[fn])):
                found.append("%s::%s" % [f, fn])
    return found

func test_E_aucun_test_ne_sonde_le_port_mort_apres_room_ready():
    assert_eq(_offenders(), [],
        "un test qui sonde DEAD_URL après room_ready dépend du délai de refus TCP du système")

func test_E_les_helpers_reseau_visent_le_relais_muet():
    for f in ["test_end_to_end_match.gd", "test_food_wars_024_verification.gd"]:
        var funcs := _functions(FileAccess.get_file_as_string(TESTS_DIR + "/" + f))
        assert_true(funcs.has("_networked_shell"), "%s : prérequis, le helper existe" % f)
        var body := String(funcs.get("_networked_shell", ""))
        assert_false(body.contains("DEAD_URL"), "%s : _networked_shell ne vise plus le port mort" % f)
        assert_string_contains(body, "_relay.url()")

func test_E_le_detecteur_sait_designer_un_fautif():
    # Contre-épreuve : la mesure ci-dessus doit savoir échouer.
    var src := "\n".join([
        "func test_fautif():",
        "    MatchSession.create_room(DEAD_URL)",
        "    _transport()._dispatch('{\"t\":\"room_ready\"}')",
        "    MatchSession._process(0.016)",
        "",
        "func test_sain_sonde_avant():",
        "    MatchSession.create_room(DEAD_URL)",
        "    MatchSession._process(0.016)",
        "    _transport()._dispatch('{\"t\":\"room_ready\"}')",
        "",
        "func test_sain_relais():",
        "    MatchSession.create_room(_relay.url())",
        "    _transport()._dispatch('{\"t\":\"room_ready\"}')",
        "    MatchSession._process(0.016)",
        "",
        "func test_sain_transport_relache():",
        "    ms.create_room(DEAD_URL)",
        "    ms._transport._dispatch('{\"t\":\"room_ready\"}')",
        "    assert_null(ms._transport, \"relâché\")",
        "    ms._process(0.016)",
    ])
    var funcs := _functions(src)
    assert_eq(funcs.size(), 4)
    assert_true(_probes_dead_socket_after_ready(String(funcs["test_fautif"])))
    assert_false(_probes_dead_socket_after_ready(String(funcs["test_sain_sonde_avant"])))
    assert_false(_probes_dead_socket_after_ready(String(funcs["test_sain_relais"])))
    assert_false(_probes_dead_socket_after_ready(String(funcs["test_sain_transport_relache"])),
        "un _process() sur un transport déjà relâché ne sonde rien")
