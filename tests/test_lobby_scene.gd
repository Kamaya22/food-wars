extends GutTest

# Vérification du ticket food-wars-021 : « Scènes de lobby — menu, créer /
# rejoindre une room par code ».
#
# La suite existante couvre la LOGIQUE de MatchSession (test_match_session.gd) et
# le décodage des trames du relais (test_websocket_transport.gd), mais rien ne
# reliait les deux bouts : trame du relais → MatchSession → texte réellement
# affiché par le lobby. Trois des cinq critères d'acceptation vivent exactement
# là. On les câble ici de bout en bout, sans écran ni relais :
#
#   * la moitié « transport » est pilotée en injectant les vraies trames de
#     contrôle du relais dans WebSocketTransport._dispatch(), comme le fait déjà
#     tests/test_websocket_transport.gd ;
#   * la moitié « scène » instancie lobby.tscn / match.tscn comme de vrais nœuds
#     sous GUT (_ready() s'exécute, la hiérarchie est construite par _build()) et
#     lit le texte du Label d'état.
#
# lobby.gd s'abonne à l'identifiant global `MatchSession`, c'est-à-dire au nœud
# autoload : ces tests pilotent donc le singleton, et after_each() le remet à
# zéro (leave()) pour qu'aucun état ne fuie vers les tests suivants.

const LOBBY_SCENE := "res://presentation/scenes/lobby.tscn"
const MATCH_SCENE := "res://presentation/scenes/match.tscn"
const MATCH_SESSION_SCRIPT := "res://presentation/match_session.gd"

# URL syntaxiquement valide vers un port mort : connect_to_url() est non bloquant
# et on ne sonde jamais ce socket (on injecte les trames à la main).
const DEAD_URL := "ws://127.0.0.1:9"

# Contenu : la FIXTURE (tests/fixtures/), comme le reste de la suite. L'autoload a
# chargé le contenu de production dans son _ready() ; sur un clone frais
# (content/compiled/ gitignoré) c'est une ContentDB vide, que MatchSession refuse
# désormais de jouer (food-wars-025). Ces tests portent sur l'aiguillage des
# écrans, pas sur le contenu réel : ils ne doivent pas dépendre d'un fichier
# généré. On rend l'état de boot intact aux suites suivantes.
var _prod_db: ContentDB = null
var _prod_problem: String = ""

func before_all():
    _prod_db = MatchSession.db()
    _prod_problem = MatchSession.content_problem()
    MatchSession.boot(MatchContent.db())

func after_all():
    MatchSession.boot(_prod_db)

func after_each():
    # Le singleton est partagé par tout le run : on le rend inerte après usage,
    # sinon son _process() continuerait à sonder un socket mort à chaque frame.
    MatchSession.leave()
    # Un test fait volontairement changer de scène courante : on démonte.
    var tree := get_tree()
    if tree.current_scene != null:
        var cs := tree.current_scene
        tree.current_scene = null
        cs.get_parent().remove_child(cs)
        cs.free()

# --- utilitaires ---

func _lobby() -> Control:
    var scene: PackedScene = load(LOBBY_SCENE)
    var node: Control = scene.instantiate()
    add_child_autofree(node)     # déclenche _ready() → _build() + branchements
    return node

func _find_button(root: Node, label: String) -> Button:
    for c in root.get_children():
        if c is Button and (c as Button).text == label:
            return c
        var found := _find_button(c, label)
        if found != null:
            return found
    return null

func _labels(root: Node, out: Array = []) -> Array:
    for c in root.get_children():
        if c is Label:
            out.append(c)
        _labels(c, out)
    return out

func _transport() -> WebSocketTransport:
    return MatchSession._transport as WebSocketTransport

# --- Critère 1 : scène de menu principal, définie comme scène de démarrage ---

func test_critere1_la_scene_de_demarrage_du_projet_est_le_lobby():
    assert_eq(String(ProjectSettings.get_setting("application/run/main_scene", "")),
        LOBBY_SCENE, "project.godot doit démarrer sur le lobby")
    assert_true(ResourceLoader.exists(LOBBY_SCENE), "la scène de démarrage doit exister")

func test_critere1_le_lobby_instancie_expose_ses_commandes():
    var lobby := _lobby()
    assert_not_null(_find_button(lobby, "Créer une room"), "bouton « Créer une room »")
    assert_not_null(_find_button(lobby, "Rejoindre"), "bouton « Rejoindre »")
    assert_not_null(lobby._code_input, "champ de saisie du code")
    assert_eq(lobby._code_input.placeholder_text, "CODE")
    assert_true(lobby._status.is_inside_tree(),
        "le label d'état est réellement dans la hiérarchie affichée")
    assert_true(_labels(lobby).has(lobby._status), "le label d'état est un Label de la scène")

func test_l_autoload_match_session_est_actif_et_charge_le_contenu_de_production():
    var decl := String(ProjectSettings.get_setting("autoload/MatchSession", ""))
    assert_true(decl.begins_with("*"),
        "l'autoload doit être ACTIF (préfixe `*`), pas seulement préchargé — vu : %s" % decl)
    assert_eq(decl.trim_prefix("*"), MATCH_SESSION_SCRIPT)
    var node := get_tree().root.get_node_or_null("MatchSession")
    assert_not_null(node, "le nœud autoload doit exister sous /root")
    # _ready() charge le contenu compilé. Non nul même si le fichier manque :
    # ContentLoader rend toujours une ContentDB (vide) plutôt que null.
    # Ce que _ready() a chargé est mis de côté dans before_all(), avant l'injection
    # de la fixture.
    assert_not_null(_prod_db, "_ready() a produit une ContentDB, jamais null")
    if not FileAccess.file_exists(GameContent.CONTENT_PATH):
        # Clone frais (food-wars-025) : l'état « injouable » est FIGÉ, plus masqué
        # par un pending() — le boot doit l'avoir retenu, avec sa raison.
        assert_null(_prod_db.match_config, "aucune config de match sans content.json")
        assert_true(_prod_problem.contains("fichier introuvable"),
            "la raison du chargeur survit jusqu'à MatchSession, vu : %s" % _prod_problem)
        return
    assert_eq(_prod_problem, "", "le contenu compilé se charge sans erreur")
    assert_gt(_prod_db.ingredients.size(), 0, "le contenu de production est chargé au boot")

# --- Chargement du contenu de production (ce que le lobby a dans les mains) ---

func test_load_db_sur_json_invalide_rend_une_db_vide_et_crie():
    var path := "user://contenu_casse_test.json"
    var f := FileAccess.open(path, FileAccess.WRITE)
    f.store_string("{ceci n'est pas du JSON")
    f.close()
    var db := GameContent.load_db(path)
    assert_not_null(db, "jamais null, même sur JSON illisible")
    assert_eq(db.ingredients.size(), 0, "db vide plutôt qu'un plantage")
    assert_null(db.match_config, "aucune config de match sur contenu illisible")
    assert_push_error("Contenu injouable")
    DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

# --- Critère 2 : héberger une partie affiche le code de room reçu du relais ---

func test_critere2_creer_une_room_envoie_create_au_relais():
    var lobby := _lobby()
    _find_button(lobby, "Créer une room").pressed.emit()
    assert_eq(lobby._status.text, "Connexion au relais…")
    assert_not_null(_transport(), "un WebSocketTransport est ouvert")
    assert_eq(_transport()._pending_control, {"t": "create"},
        "la trame de contrôle envoyée au relais est bien `create`")

func test_critere2_le_code_de_room_du_relais_arrive_jusqu_au_label_du_lobby():
    var lobby := _lobby()
    _find_button(lobby, "Créer une room").pressed.emit()
    # Trame de contrôle réelle du relais Node.
    _transport()._dispatch('{"t":"created","code":"WOK7"}')
    assert_eq(lobby._status.text, "Code de room : WOK7 — en attente de l'adversaire",
        "le code reçu du relais doit être affiché tel quel")

# --- Critère 3 : rejoindre par code saisi, erreurs affichées ---

func test_critere3_le_code_saisi_est_envoye_au_relais_dans_la_trame_join():
    var lobby := _lobby()
    lobby._code_input.text = "  wok7  "     # espaces parasites d'un copier-coller
    _find_button(lobby, "Rejoindre").pressed.emit()
    assert_eq(lobby._status.text, "Connexion au relais…")
    # food-wars-026 : le relais ne génère que des codes en majuscules ; la saisie
    # est nettoyée PUIS mise en majuscules, un code dicté à l'oral et tapé en
    # minuscules désigne la même room.
    assert_eq(_transport()._pending_control, {"t": "join", "code": "WOK7"},
        "le code saisi est nettoyé, mis en majuscules, puis transmis au relais")

func test_critere3_l_erreur_du_relais_est_affichee_dans_le_lobby():
    var lobby := _lobby()
    lobby._code_input.text = "ZZZZ"
    _find_button(lobby, "Rejoindre").pressed.emit()
    _transport()._dispatch('{"t":"error","reason":"unknown_code"}')
    assert_eq(lobby._status.text, "Session terminée : relais : unknown_code",
        "error{reason} du relais doit être visible à l'écran")

func test_critere3_toute_raison_d_erreur_du_relais_remonte_a_l_ecran():
    for reason in ["room_full", "bad_request", "unknown_code"]:
        var lobby := _lobby()
        _find_button(lobby, "Rejoindre").pressed.emit()
        _transport()._dispatch('{"t":"error","reason":"%s"}' % reason)
        assert_eq(lobby._status.text, "Session terminée : relais : %s" % reason)
        MatchSession.leave()
        lobby.free()

# --- Critère 4 : passage à la scène de match sur room_ready ---

func test_critere4_room_ready_hote_demarre_le_match():
    # Instance isolée (pas le singleton) : _on_room_ready construit une vraie
    # NetSession hôte, qu'on ne veut pas voir ticker sur un socket mort.
    var ms = load(MATCH_SESSION_SCRIPT).new()
    autofree(ms)
    ms.boot(MatchContent.db())
    ms.create_room(DEAD_URL)
    var started: Array = []
    ms.match_started.connect(func(h): started.append(h))
    ms._transport._dispatch('{"t":"room_ready","role":"host","seed":4242,"opponent_id":"guest"}')
    assert_eq(started, [true], "match_started(is_host=true) part sur room_ready")
    assert_true(ms.is_host())
    assert_eq(ms.local_id(), "host")
    assert_eq(int(ms.view()["phase"]), GameState.Phase.PLANNING,
        "la partie démarre en planification avec la graine du relais")
    ms.leave()

func test_critere4_room_ready_invite_demarre_le_match():
    var ms = load(MATCH_SESSION_SCRIPT).new()
    autofree(ms)
    ms.boot(MatchContent.db())
    ms.join_room("WOK7", DEAD_URL)
    var started: Array = []
    ms.match_started.connect(func(h): started.append(h))
    ms._transport._dispatch('{"t":"room_ready","role":"guest","seed":4242,"opponent_id":"host"}')
    assert_eq(started, [false], "match_started(is_host=false) côté invité")
    assert_false(ms.is_host())
    assert_eq(ms.local_id(), "guest")
    ms.leave()

func test_critere4_le_lobby_bascule_sur_la_scene_de_match():
    var lobby := _lobby()
    MatchSession.match_started.emit(true)
    assert_eq(lobby._status.text, "Match démarré (hôte)")
    # change_scene_to_file() est différé : deux frames suffisent à l'appliquer.
    await get_tree().process_frame
    await get_tree().process_frame
    var cs := get_tree().current_scene
    assert_not_null(cs, "la scène de match doit avoir été instanciée")
    if cs == null:
        return
    assert_eq(cs.scene_file_path, MATCH_SCENE)
    # after_each() démonte la scène courante.

func test_critere4_la_scene_de_match_affiche_la_phase_et_le_minuteur():
    var scene: PackedScene = load(MATCH_SCENE)
    var m: Control = scene.instantiate()
    add_child_autofree(m)
    MatchSession.view_updated.emit({"phase": GameState.Phase.EXECUTION, "phase_time_left": 12.3})
    assert_eq(m._header.text, "EXÉCUTION — 13 s",
        "la coquille de match réagit bien aux vues poussées par la session")

# --- Critère 5 : états de connexion visibles ---

func test_critere5_les_etats_de_connexion_defilent_dans_le_label():
    var lobby := _lobby()
    var seen: Array = [lobby._status.text]
    _find_button(lobby, "Créer une room").pressed.emit()
    seen.append(lobby._status.text)                                  # connexion
    _transport()._dispatch('{"t":"created","code":"ABCD"}')
    seen.append(lobby._status.text)                                  # attente du pair
    _transport()._dispatch('{"t":"error","reason":"room_full"}')
    seen.append(lobby._status.text)                                  # échec
    assert_eq(seen, [
        "",
        "Connexion au relais…",
        "Code de room : ABCD — en attente de l'adversaire",
        "Session terminée : relais : room_full",
    ], "les trois états de connexion doivent être successivement visibles")

func test_critere5_la_perte_du_pair_est_visible_dans_le_lobby():
    var lobby := _lobby()
    MatchSession.session_ended.emit("host_disconnected")
    assert_eq(lobby._status.text, "Session terminée : host_disconnected")

# --- Stabilité de l'autoload partagé ---

func test_l_autoload_ne_garde_aucun_etat_apres_leave():
    MatchSession.create_room(DEAD_URL)
    MatchSession.leave()
    assert_eq(MatchSession.view(), {}, "plus de session → vue vide")
    assert_false(MatchSession.is_host())
    assert_eq(MatchSession.local_id(), "")
    assert_null(MatchSession._transport, "le transport est relâché")
    MatchSession._process(0.016)     # boucle de frame inerte : ne doit pas planter
    assert_not_null(MatchSession.db(), "le contenu chargé au boot survit à leave()")
