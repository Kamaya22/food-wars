extends GutTest

# Vérification du ticket food-wars-024 : « Partie complète jouable à la main, de
# bout en bout ».
#
# Les tickets 021-023 ont livré les morceaux et les ont couverts un par un. Ce
# fichier couvre ce qu'aucun d'eux ne pouvait couvrir : la CHAÎNE. Un lobby juste,
# des presenters justes et trois écrans justes ne font pas une partie jouable si
# l'aiguillage entre eux est faux.
#
# Deux règles de méthode, héritées de tests/test_lobby_scene.gd :
#
#   * on n'appelle jamais un gestionnaire directement — on émet le signal que le
#     geste de souris émettrait (`Button.pressed`, `ItemList.item_activated`,
#     qui EST le double-clic). Un test qui appelle `_on_ready_pressed()` ne
#     prouve pas que le bouton est branché ;
#   * la moitié réseau est pilotée en injectant les vraies trames du relais dans
#     `WebSocketTransport._dispatch()`, jamais en émettant les signaux de
#     `MatchSession` à la main. C'est la seule façon de prouver que `host_left`
#     arrive bien jusqu'à l'écran.
#
# Les écrans s'abonnent à l'identifiant global `MatchSession`, c'est-à-dire au
# nœud autoload : ces tests pilotent donc le singleton, et after_each() le remet
# à zéro.

const LOBBY_SCENE := "res://presentation/scenes/lobby.tscn"
const MATCH_SCENE := "res://presentation/scenes/match.tscn"
const MATCH_SESSION_SCRIPT := "res://presentation/match_session.gd"

# URL syntaxiquement valide vers un port mort, pour les seuls tests qui ne SONDENT
# jamais le socket (`connect_to_url()` ne bloque pas). Dès que `_process()` tourne,
# le socket est sondé : sur un port mort, sa fermeture arrive au rythme du système
# (immédiate sous Linux) et clôt la session — food-wars-033. Les sessions sondées
# passent donc par `_relay`, un relais qui ne répond jamais.
const DEAD_URL := "ws://127.0.0.1:9"

# Relais muet (tests/fixtures/silent_relay.gd) : le socket reste en connexion tant
# qu'il vit, sur tous les systèmes. Un par test, fermé APRÈS MatchSession.leave().
var _relay: SilentRelay = null

# Contenu : la FIXTURE (tests/fixtures/), comme le reste de la suite. L'autoload a
# chargé le contenu de production dans son _ready() ; sur un clone frais
# (content/compiled/ gitignoré) c'est une ContentDB vide, que MatchSession refuse
# désormais de jouer (food-wars-025). Ces tests portent sur l'aiguillage des
# écrans, pas sur le contenu réel : ils ne doivent pas dépendre d'un fichier
# généré. On rend l'état de boot intact aux suites suivantes.
var _prod_db: ContentDB = null

func before_all():
    _prod_db = MatchSession.db()
    MatchSession.boot(MatchContent.db())

func after_all():
    MatchSession.boot(_prod_db)

func before_each():
    _relay = SilentRelay.new()
    _relay.start()

func after_each():
    MatchSession.leave()
    _relay.stop()     # après leave() : le socket client tombe avec le relais
    var tree := get_tree()
    if tree.current_scene != null:
        var cs := tree.current_scene
        tree.current_scene = null
        cs.get_parent().remove_child(cs)
        cs.free()

# --- utilitaires ---

func _instantiate(path: String) -> Control:
    var scene: PackedScene = load(path)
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

func _label_texts(root: Node, out: Array = []) -> Array:
    for c in root.get_children():
        if c is Label:
            out.append((c as Label).text)
        _label_texts(c, out)
    return out

func _transport() -> WebSocketTransport:
    return MatchSession._transport as WebSocketTransport

# Ouvre une vraie session réseau sur le relais muet, en injectant la trame
# `room_ready` du relais. Rend la coquille de match instanciée.
func _networked_shell(role: String) -> Control:
    if role == "host":
        MatchSession.create_room(_relay.url())
    else:
        MatchSession.join_room("WOK7", _relay.url())
    var opponent := "guest" if role == "host" else "host"
    _transport()._dispatch('{"t":"room_ready","role":"%s","seed":4242,"opponent_id":"%s"}'
        % [role, opponent])
    return _instantiate(MATCH_SCENE)

# =============================================================================
# Critère 1 — duel complet menu → lobby → planning → exécution → jugement
# =============================================================================

func test_critere1_une_partie_entiere_se_joue_a_la_souris_du_lobby_au_verdict():
    var lobby := _instantiate(LOBBY_SCENE)

    # --- Geste 1 : « Partie locale » dans le lobby ---
    _find_button(lobby, "Partie locale (sans relais)").pressed.emit()
    await get_tree().process_frame
    await get_tree().process_frame
    var shell := get_tree().current_scene
    assert_not_null(shell, "le lobby doit avoir basculé sur la scène de match")
    if shell == null:
        return
    assert_eq(shell.scene_file_path, MATCH_SCENE)

    # --- Planning : la coquille a monté l'écran de la phase ---
    MatchSession._process(0.016)
    assert_true(shell._screen is PlanningScreen,
        "la phase PLANNING doit monter l'écran de planning")
    var planning: PlanningScreen = shell._screen
    assert_string_contains(shell._header.text, "PLANNING")

    # --- Geste 2 : double-clic sur un ingrédient abordable ---
    planning._catalog.item_activated.emit(0)
    MatchSession._process(0.016)
    assert_eq(MatchSession.view()["you"]["ingredients"].size(), 1,
        "le double-clic sur le catalogue ajoute bien l'ingrédient")

    # --- Geste 3 : double-clic sur une action ---
    planning._actions.item_activated.emit(0)
    MatchSession._process(0.016)
    assert_eq(MatchSession.view()["you"]["timeline"].size(), 1,
        "le double-clic sur les actions remplit bien la timeline")

    # --- Geste 4 : « Je suis prêt » ---
    _find_button(planning, planning._ready_btn.text).pressed.emit()
    MatchSession._process(0.016)
    assert_eq(int(MatchSession.view()["phase"]), GameState.Phase.EXECUTION,
        "les deux joueurs prêts → exécution")
    assert_true(shell._screen is ExecutionScreen,
        "la coquille doit avoir échangé l'écran de planning contre celui d'exécution")

    # --- Exécution : on pousse le temps jusqu'au verdict ---
    var guard := 0
    while int(MatchSession.view()["phase"]) != GameState.Phase.FINISHED and guard < 100000:
        MatchSession._process(1.0)
        guard += 1
    assert_lt(guard, 100000, "la partie doit atteindre FINISHED")
    assert_true(shell._screen is JudgmentScreen,
        "JUDGMENT et FINISHED montent l'écran de jugement")

    # --- Jugement : un verdict lisible est réellement affiché ---
    var verdict: String = (shell._screen as JudgmentScreen)._outcome.text
    assert_true(["VICTOIRE", "DÉFAITE", "ÉGALITÉ"].has(verdict),
        "l'écran de fin doit annoncer un verdict, vu : « %s »" % verdict)

func test_critere1_le_retour_au_menu_depuis_le_verdict_redonne_une_partie_neuve():
    # Le second aller-retour est le vrai test : c'est lui qui attrape une session
    # périmée laissée derrière par la première partie.
    var lobby := _instantiate(LOBBY_SCENE)
    _find_button(lobby, "Partie locale (sans relais)").pressed.emit()
    MatchSession.submit(PlanningPresenter.add_ingredient("boeuf"))
    assert_eq(MatchSession.view()["you"]["ingredients"], ["boeuf"])

    MatchSession.leave()
    _find_button(lobby, "Partie locale (sans relais)").pressed.emit()
    assert_eq(MatchSession.view()["you"]["ingredients"], [],
        "la nouvelle partie repart d'un panier vide")
    assert_eq(int(MatchSession.view()["phase"]), GameState.Phase.PLANNING,
        "…et d'une phase de planification")

# =============================================================================
# Critère 2 — déconnexion de l'invité : pause visible puis reprise
# =============================================================================

func test_critere2_le_depart_de_l_invite_est_annonce_avec_la_fenetre_de_30_s():
    var shell := _networked_shell("host")
    _transport()._dispatch('{"t":"peer_left"}')
    assert_eq(shell._banner.text, "guest s'est déconnecté — 30 s pour revenir…",
        "la trame `peer_left` du relais doit produire une pause visible")

func test_critere2_le_retour_de_l_invite_est_annonce_dans_le_bandeau():
    var shell := _networked_shell("host")
    _transport()._dispatch('{"t":"peer_left"}')
    _transport()._dispatch('{"t":"peer_rejoined"}')
    assert_eq(shell._banner.text, "guest est de retour.",
        "la trame `peer_rejoined` doit lever la pause à l'écran")

func test_critere2_la_pause_ne_met_pas_fin_a_la_partie():
    # Une pause est transitoire : l'écran de la phase doit rester en place, sinon
    # la reprise n'a plus rien à reprendre.
    var shell := _networked_shell("host")
    MatchSession._process(0.016)
    _transport()._dispatch('{"t":"peer_left"}')
    MatchSession._process(0.016)
    assert_true(shell._screen is PlanningScreen,
        "l'écran de la phase survit à la pause")
    assert_ne(MatchSession.view(), {}, "la session est toujours vivante")

# =============================================================================
# Critère 3 — room_closed et host_left mènent à un écran de fin explicite
# =============================================================================

func test_critere3_host_left_mene_l_invite_a_un_ecran_de_fin_explicite():
    var shell := _networked_shell("guest")
    _transport()._dispatch('{"t":"host_left"}')
    assert_true(shell.is_ended(), "la coquille doit se déclarer terminée")
    assert_string_contains(shell._banner.text, "Partie interrompue")
    var texts := _label_texts(shell._screen)
    assert_true(String("\n".join(PackedStringArray(texts))).contains("L'hôte a quitté la partie"),
        "l'écran de fin doit expliquer la cause en clair, vu : %s" % str(texts))
    assert_not_null(_find_button(shell._screen, "Retour au menu"),
        "l'écran de fin doit offrir une sortie vers le lobby")

func test_critere3_room_closed_mene_l_hote_a_un_ecran_de_fin_explicite():
    var shell := _networked_shell("host")
    _transport()._dispatch('{"t":"room_closed"}')
    assert_true(shell.is_ended(), "la coquille doit se déclarer terminée")
    var texts := _label_texts(shell._screen)
    assert_true(String("\n".join(PackedStringArray(texts))).contains("ne s'est pas reconnecté"),
        "l'écran de fin doit expliquer l'expiration de la fenêtre, vu : %s" % str(texts))

func test_critere3_l_ecran_de_fin_ne_se_fait_pas_ecraser_par_la_vue_suivante():
    # Le défaut que ce test garde : `_process` continue d'émettre `view_updated`
    # après la fin de session. Un écran de fin qui ne verrouille pas l'aiguillage
    # se fait remplacer par l'écran de planning à la frame suivante, et le joueur
    # se retrouve devant une partie d'apparence vivante mais morte.
    var shell := _networked_shell("host")
    _transport()._dispatch('{"t":"room_closed"}')
    for i in range(5):
        MatchSession._process(1.0)
    assert_true(shell.is_ended(), "la fin de session est un état, pas un message fugace")
    assert_null(_find_button(shell._screen, "Je suis prêt"),
        "l'écran de planning ne doit pas revenir après la fin de la partie")
    assert_not_null(_find_button(shell._screen, "Retour au menu"),
        "l'écran de fin reste en place")

func test_critere3_le_retour_au_menu_de_l_ecran_de_fin_ramene_vraiment_au_lobby():
    var shell := _networked_shell("guest")
    _transport()._dispatch('{"t":"host_left"}')
    _find_button(shell._screen, "Retour au menu").pressed.emit()
    await get_tree().process_frame
    await get_tree().process_frame
    var cs := get_tree().current_scene
    assert_not_null(cs, "le lobby doit avoir été instancié")
    if cs == null:
        return
    assert_eq(cs.scene_file_path, LOBBY_SCENE)
    assert_eq(MatchSession.view(), {}, "la session morte est relâchée en repartant")

func test_le_bouton_quitter_la_partie_abandonne_en_cours_de_partie():
    # Distinct du « Retour au menu » de l'écran de fin : celui-ci sert à
    # abandonner une partie encore vivante.
    var shell := _networked_shell("host")
    MatchSession._process(0.016)
    var quit_btn := _find_button(shell, "Quitter la partie")
    assert_not_null(quit_btn, "la coquille porte un bouton d'abandon")
    if quit_btn == null:
        return
    quit_btn.pressed.emit()
    await get_tree().process_frame
    await get_tree().process_frame
    assert_eq(get_tree().current_scene.scene_file_path, LOBBY_SCENE)
    assert_eq(MatchSession.view(), {}, "abandonner relâche la session")

# =============================================================================
# Relevé de revue de food-wars-021 — session périmée après un second open_socket
# =============================================================================

func test_relever021_une_seconde_room_ne_laisse_pas_la_session_precedente_tourner():
    MatchSession.create_room(DEAD_URL)
    _transport()._dispatch('{"t":"room_ready","role":"host","seed":42,"opponent_id":"guest"}')
    assert_ne(MatchSession.view(), {}, "prérequis : une session est bien ouverte")
    var stale: NetSession = MatchSession._session

    # Retour au lobby puis nouvelle room, désormais atteignable en jeu.
    MatchSession.create_room(DEAD_URL)
    assert_null(MatchSession._session,
        "la session précédente ne doit pas survivre à l'ouverture d'un nouveau socket")
    assert_eq(MatchSession.view(), {}, "…donc plus de vue tant que room_ready n'est pas arrivée")
    assert_false(MatchSession.is_host(), "le rôle précédent ne survit pas non plus")
    assert_eq(MatchSession.local_id(), "", "ni l'identité précédente")
    assert_not_null(stale, "la session périmée existait bien avant l'appel")

func test_relever021_le_transport_precedent_est_relache_par_un_second_open_socket():
    MatchSession.create_room(DEAD_URL)
    var first := MatchSession._transport
    MatchSession.create_room(DEAD_URL)
    assert_ne(MatchSession._transport, first,
        "un nouveau socket remplace l'ancien plutôt que de coexister avec lui")

# =============================================================================
# Relevé de revue de food-wars-021 — cycle de références de InMemoryTransport
# =============================================================================

func test_relever021_close_casse_le_cycle_de_references_de_pair():
    # `pair()` construit a._peers[guest] = b et b._peers[host] = a : un cycle fort
    # que le comptage de références de Godot ne peut pas défaire. Chaque « Partie
    # locale » fuit donc ses deux transports (« ObjectDB instances leaked at exit »).
    var p := InMemoryTransport.pair("h", "g")
    var a: InMemoryTransport = p[0]
    var b: InMemoryTransport = p[1]
    assert_eq(a._peers.size(), 1, "prérequis : les deux transports se tiennent")
    assert_eq(b._peers.size(), 1)
    a.close()
    assert_eq(a._peers.size(), 0, "close() relâche les pairs de ce transport")
    assert_eq(b._peers.size(), 0, "…et se propage au pair, sinon le cycle tient toujours")

func test_relever021_close_est_idempotent_et_laisse_send_inerte():
    var p := InMemoryTransport.pair("h", "g")
    var a: InMemoryTransport = p[0]
    var b: InMemoryTransport = p[1]
    var seen: Array = []
    b.message_received.connect(func(_f, m): seen.append(m))
    a.close()
    a.close()   # ne doit pas planter
    a.send("g", {"x": 1})
    assert_eq(seen, [], "un transport fermé n'achemine plus rien")

func test_relever021_leave_ferme_les_transports_du_mode_local():
    var ms = load(MATCH_SESSION_SCRIPT).new()
    autofree(ms)
    ms.boot(MatchContent.db())
    ms.start_local(1.0, 7)
    var t: InMemoryTransport = ms._transport
    ms.leave()
    assert_eq(t._peers.size(), 0,
        "leave() doit fermer le transport, sinon la paire du mode local fuit")

# =============================================================================
# Relevé n°1 de la revue de food-wars-022 — la frontière de presentation/
# =============================================================================

# Règle structurante du Plan 4, contrôlée à la main à chaque revue depuis 021 :
# seul `presentation/match_session.gd` connaît le moteur et le transport. Les
# écrans ne parlent qu'à view() / submit() / db() et aux signaux.
const ENGINE_SYMBOLS := ["GameCore", "NetSession", "Protocol.", "Reconciler", "Transport"]
const BOUNDARY_CROSSER := "res://presentation/match_session.gd"

func _presentation_gd_files() -> PackedStringArray:
    var out := PackedStringArray()
    var stack: Array = ["res://presentation"]
    while not stack.is_empty():
        var dir_path: String = String(stack.pop_back())
        var d := DirAccess.open(dir_path)
        if d == null:
            continue
        for sub in d.get_directories():
            stack.append(dir_path.path_join(sub))
        for f in d.get_files():
            if f.ends_with(".gd"):
                out.append(dir_path.path_join(f))
    return out

func test_relever022_seul_match_session_connait_le_moteur_et_le_transport():
    var files := _presentation_gd_files()
    assert_gt(files.size(), 5, "le scan de presentation/ doit trouver les écrans et les presenters")
    var offenders: Array = []
    for path in files:
        if path == BOUNDARY_CROSSER:
            continue
        var src := FileAccess.get_file_as_string(path)
        for symbol in ENGINE_SYMBOLS:
            if src.contains(symbol):
                offenders.append("%s → %s" % [path, symbol])
    assert_eq(offenders.size(), 0,
        "seul match_session.gd franchit la frontière ; fautifs : %s" % str(offenders))

# =============================================================================
# Relevé n°3 de la revue de food-wars-022 — judgment_screen.gd n'était couvert
# par rien sur son geste de sortie.
#
# La vérification de food-wars-023 avait justifié la réserve en disant que
# `change_scene_to_file` n'était pas exerçable sous `gut_cmdln`. C'est faux :
# tests/test_lobby_scene.gd le fait déjà (appel réel, deux `process_frame`,
# contrôle de `current_scene.scene_file_path`, démontage en `after_each`). Même
# recette ici, pour le seul geste du critère 5 de 023 qui restait non exercé.
# =============================================================================

func test_relever022_le_retour_au_menu_de_l_ecran_de_jugement_ramene_au_lobby():
    var judgment := JudgmentScreen.new()
    add_child_autofree(judgment)
    MatchSession.start_local(1.0, 1234)
    assert_ne(MatchSession.view(), {}, "prérequis : une partie est en cours")

    _find_button(judgment, "Retour au menu").pressed.emit()
    await get_tree().process_frame
    await get_tree().process_frame
    var cs := get_tree().current_scene
    assert_not_null(cs, "le lobby doit avoir été instancié")
    if cs == null:
        return
    assert_eq(cs.scene_file_path, LOBBY_SCENE,
        "le bouton de l'écran de jugement ramène bien à la scène de lobby")
    assert_eq(MatchSession.view(), {},
        "et il relâche la partie terminée au passage")

# =============================================================================
# Relevé de revue de food-wars-021 — centrage du bloc du lobby
#
# `PRESET_CENTER` est appliqué au VBoxContainer alors que sa taille est encore
# nulle : les offsets calculés à cet instant valent zéro, et le bloc se pose avec
# son coin supérieur gauche au centre au lieu d'y poser son centre.
# =============================================================================

func _first_vbox(root: Node) -> VBoxContainer:
    for c in root.get_children():
        if c is VBoxContainer:
            return c
        var found := _first_vbox(c)
        if found != null:
            return found
    return null

# La scène est ancrée en PRESET_FULL_RECT : elle prend la taille de son parent.
# Sous GUT ce parent est le nœud de test, dont la taille ne veut rien dire — d'où
# ce porteur dimensionné, qui joue le rôle de la fenêtre de jeu.
func _framed(path: String, frame: Vector2) -> Control:
    var holder := Control.new()
    holder.size = frame
    add_child_autofree(holder)
    var node: Control = (load(path) as PackedScene).instantiate()
    holder.add_child(node)
    return node

func test_relever021_le_bloc_du_lobby_est_centre_et_non_decale_d_une_demi_taille():
    var lobby := _framed(LOBBY_SCENE, Vector2(1000, 600))
    await get_tree().process_frame
    await get_tree().process_frame
    assert_eq(lobby.size, Vector2(1000, 600), "prérequis : la scène occupe bien le cadre")
    var box := _first_vbox(lobby)
    assert_not_null(box, "le lobby pose bien un VBoxContainer")
    if box == null:
        return
    assert_gt(box.size.x, 0.0, "prérequis : le bloc a fini par prendre une taille")
    assert_gt(box.size.y, 0.0, "prérequis : le bloc a une hauteur")
    var target := lobby.size / 2.0
    var box_center := box.global_position - lobby.global_position + box.size / 2.0
    assert_almost_eq(box_center.x, target.x, 1.0,
        "le CENTRE du bloc doit tomber au centre, pas son coin")
    assert_almost_eq(box_center.y, target.y, 1.0,
        "le CENTRE du bloc doit tomber au centre, pas son coin")

# =============================================================================
# Relevé n°2 de la revue de food-wars-022 — le dimensionnement de l'écran de
# planning, jamais observé jusqu'ici.
#
# Mesuré au rendu (sonde jetable, 1152×648, taille de fenêtre livrée) : le
# `Control` nu de PlanningScreen tient bien par le SIZE_EXPAND_FILL du `_slot`,
# il occupe 1152×559, et les cinq colonnes tiennent — 0..200, 204..459, 463..663,
# 667..924, 928..1152. La réserve est mince : la somme des largeurs minimales des
# LABELS DE TITRE vaut 1083 px, soit 69 px de marge. Rien à corriger, mais tout à
# garder : rallonger un titre pousse la dernière colonne hors de l'écran sans que
# rien ne le signale. Vérifié : à 800 px de large, ce test tombe.
# =============================================================================

func test_relever022_les_cinq_colonnes_du_planning_tiennent_dans_la_fenetre():
    MatchSession.start_local(1.0, 1234)
    var shell := _framed(MATCH_SCENE, Vector2(1152, 648))
    await get_tree().process_frame
    MatchSession._process(0.016)
    await get_tree().process_frame
    await get_tree().process_frame
    var screen: PlanningScreen = shell._screen
    assert_not_null(screen, "prérequis : l'écran de planning est monté")
    if screen == null:
        return
    var right_edge := shell.global_position.x + shell.size.x
    for named in [["catalogue", screen._catalog], ["panier", screen._chosen],
            ["actions", screen._actions], ["timeline", screen._timeline],
            ["main", screen._hand]]:
        var list: ItemList = named[1]
        assert_lte(list.global_position.x + list.size.x, right_edge + 1.0,
            "la colonne « %s » déborde du bord droit de la fenêtre" % named[0])

# =============================================================================
# Relevé n°4 de la revue de food-wars-023 — fermeture de socket
#
# La revue demandait de MESURER avant d'agir. Mesure faite ici, et le résultat
# est écrit dans les tests plutôt que dans une note : `leave()` relâche bien sa
# dernière référence au transport, donc le WebSocketPeer est détruit et le socket
# tombe avec lui — ce n'était pas une fuite. Ce qui manquait est plus modeste :
# une fermeture EXPLICITE, pour ne pas dépendre du moment où le ramasse-miettes
# de Godot passe, et un `send()` qui refuse d'écrire dans un socket fermé.
# =============================================================================

func test_relever023_leave_relache_reellement_le_transport_websocket():
    MatchSession.create_room(DEAD_URL)
    var watcher := weakref(MatchSession._transport)
    assert_not_null(watcher.get_ref(), "prérequis : le transport est vivant")
    MatchSession.leave()
    assert_null(watcher.get_ref(),
        "leave() doit relâcher sa dernière référence : sans quoi le socket survit à la partie")

func test_relever023_close_libere_le_peer_du_transport_websocket():
    var t := WebSocketTransport.new()
    t.connect_create(DEAD_URL)
    assert_not_null(t._peer, "prérequis : un WebSocketPeer a été ouvert")
    t.close()
    assert_null(t._peer, "close() doit relâcher le peer explicitement")

func test_relever023_envoyer_dans_un_socket_non_ouvert_ne_leve_pas_d_erreur_moteur():
    # `send_text()` sur un peer qui n'est pas STATE_OPEN fait crier le moteur
    # (« Condition "ready_state != STATE_OPEN" is true »). C'est atteignable en
    # jeu : l'hôte continue de ticker et de diffuser pendant la frame où le socket
    # vient de tomber. GUT fait échouer tout test qui produit une erreur moteur
    # inattendue — c'est donc ce test qui porte l'assertion.
    var t := WebSocketTransport.new()
    t.connect_create(DEAD_URL)     # jamais ouvert : le port est mort
    t.send("guest", {"type": "snapshot"})
    t.close()
    t.send("guest", {"type": "snapshot"})   # après fermeture : inerte
    assert_true(true, "aucune erreur moteur ne doit remonter d'un envoi impossible")

func test_relever023_close_est_expose_par_l_interface_de_transport():
    # `MatchSession.leave()` ferme son transport sans savoir lequel c'est.
    var t: ITransport = ITransport.new()
    t.close()   # no-op par défaut : ne doit pas planter
    assert_true(InMemoryTransport.new().has_method("close"))
    assert_true(WebSocketTransport.new().has_method("close"))

func test_relever022_le_franchisseur_declare_designe_existe_vraiment():
    # Sans ce garde, renommer match_session.gd viderait le test précédent de son
    # sens en silence : plus aucun fichier ne serait exempté, et tous passeraient.
    assert_true(FileAccess.file_exists(BOUNDARY_CROSSER),
        "le seul fichier exempté doit exister : %s" % BOUNDARY_CROSSER)
    var src := FileAccess.get_file_as_string(BOUNDARY_CROSSER)
    var found := 0
    for symbol in ENGINE_SYMBOLS:
        if src.contains(symbol):
            found += 1
    assert_gt(found, 2,
        "match_session.gd doit bien être celui qui franchit la frontière")
