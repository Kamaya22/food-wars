extends GutTest

# Vérification INDÉPENDANTE du ticket food-wars-024 — « Partie complète jouable à
# la main, de bout en bout ». Écrit après coup, contre l'implémentation livrée,
# pour les points que `tests/test_end_to_end_match.gd` laisse en dehors de sa
# portée ou n'atteste qu'indirectement.
#
# Trois angles, et un seul principe : ne rien croire sur parole.
#
#   1. « À LA SOURIS » (critère 1). Le fichier de l'implémentation actionne
#      `Button.pressed` et `ItemList.item_activated` — les signaux que le geste
#      émettrait. C'est la preuve du CÂBLAGE, pas de la JOUABILITÉ : un bouton de
#      taille nulle, recouvert, ou hors de la fenêtre livrée est parfaitement
#      câblé et parfaitement inatteignable. Ici on pousse de vrais
#      `InputEventMouseButton` dans un viewport à la taille réelle du jeu, et
#      c'est le test de survol du moteur qui décide quel widget les reçoit. Le
#      plan tenait ce geste pour hors de portée headless : il ne l'est pas.
#
#   2. LES CHEMINS QUE LA CHECKLIST MANUELLE N'A PAS PARCOURUS. Les sections B et
#      C de `docs/MANUAL-E2E.md` (deux instances graphiques + relais Node) sont
#      déclarées non déroulées. Ce qu'elles seules pouvaient voir — le rendu, la
#      simultanéité de deux fenêtres — reste hors d'atteinte ; tout le reste est
#      couvert ici : l'invité qui traverse les trois écrans en suivant un vrai
#      hôte, et la séquence pause → expiration → écran de fin.
#
#   3. LES DEUX RÉSERVES DE REVUE LEVÉES PLUTÔT QUE CORRIGÉES. « Mesuré, pas de
#      fuite » et « les colonnes tiennent » ont été conclus par une sonde de rendu
#      depuis supprimée. Une mesure dont l'instrument n'existe plus n'est pas
#      reproductible : les deux sont refaites ici, en assertions.

const LOBBY_SCENE := "res://presentation/scenes/lobby.tscn"
const MATCH_SCENE := "res://presentation/scenes/match.tscn"
const MATCH_SESSION_SCRIPT := "res://presentation/match_session.gd"
const MANUAL_E2E := "res://docs/MANUAL-E2E.md"

# URL syntaxiquement valide vers un port mort, pour les seuls tests qui ne SONDENT
# jamais le socket (`connect_to_url()` ne bloque pas). Dès que `_process()` tourne,
# le socket est sondé : sur un port mort, sa fermeture arrive au rythme du système
# (immédiate sous Linux) et clôt la session — food-wars-033. Les sessions sondées
# passent donc par `_relay`, un relais qui ne répond jamais.
const DEAD_URL := "ws://127.0.0.1:9"

# Relais muet (tests/fixtures/silent_relay.gd) : le socket reste en connexion tant
# qu'il vit, sur tous les systèmes. Un par test, fermé APRÈS MatchSession.leave().
var _relay: SilentRelay = null

# Taille de fenêtre RÉELLEMENT livrée : `project.godot` ne déclare aucune section
# `[display]`, donc le jeu s'ouvre dans la fenêtre par défaut de Godot 4. Toute
# mesure de géométrie de ce fichier est faite à cette taille et à aucune autre —
# une géométrie « qui tient » dans une fenêtre imaginaire ne prouve rien.
const WINDOW := Vector2i(1152, 648)

var _root_size: Vector2i = Vector2i.ZERO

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
    _root_size = get_tree().root.size
    _relay = SilentRelay.new()
    _relay.start()

func after_each():
    get_tree().root.size = _root_size
    MatchSession.leave()
    _relay.stop()     # après leave() : le socket client tombe avec le relais
    var tree := get_tree()
    if tree.current_scene != null:
        var cs := tree.current_scene
        tree.current_scene = null
        cs.get_parent().remove_child(cs)
        cs.free()

# =============================================================================
# Utilitaires
# =============================================================================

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

func _instantiate(path: String) -> Control:
    var node: Control = (load(path) as PackedScene).instantiate()
    add_child_autofree(node)
    return node

# Un viewport aux dimensions de la fenêtre livrée. Les scènes sont ancrées en
# PRESET_FULL_RECT : sous GUT, leur parent est le nœud de test, dont la taille ne
# veut rien dire. Ce viewport joue le rôle de la fenêtre de jeu, et c'est lui qui
# fait le test de survol quand on y pousse un événement de souris.
func _game_viewport() -> SubViewport:
    var sv := SubViewport.new()
    sv.size = WINDOW
    sv.handle_input_locally = true
    add_child_autofree(sv)
    return sv

# Un vrai clic de souris : pressé puis relâché, à une position en pixels. C'est
# le viewport qui décide du destinataire — aucun nœud n'est désigné ici.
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

# Le double-clic de l'utilisateur : un clic simple, puis un second marqué
# `double_click` — c'est cette marque qu'`ItemList` traduit en `item_activated`.
func _mouse_double_click(vp: Viewport, pos: Vector2) -> void:
    _mouse_click(vp, pos)
    _mouse_click(vp, pos, true)

func _item_center(list: ItemList, index: int) -> Vector2:
    var r := list.get_item_rect(index)
    return list.global_position + r.position + r.size / 2.0

func _phase() -> int:
    return int(MatchSession.view().get("phase", -1))

# Ouvre une vraie session réseau sur le relais muet en injectant la trame
# `room_ready` du relais, et rend la coquille de match instanciée.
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
# Critère 1 — « duel complet menu → lobby → planning → exécution → jugement À LA
# SOURIS ». Les tests ci-dessous ne touchent aucun signal d'interface : ils
# poussent des événements de souris et laissent le moteur trouver la cible.
# =============================================================================

func test_critere1_le_bouton_du_lobby_est_atteignable_par_un_vrai_clic_de_souris():
    var vp := _game_viewport()
    var lobby: Control = (load(LOBBY_SCENE) as PackedScene).instantiate()
    autofree(lobby)
    vp.add_child(lobby)
    await get_tree().process_frame
    await get_tree().process_frame

    var btn := _find_button(lobby, "Partie locale (sans relais)")
    assert_not_null(btn, "le lobby doit porter le bouton de partie locale")
    if btn == null:
        return
    var rect := btn.get_global_rect()
    assert_true(vp.get_visible_rect().encloses(rect),
        "le bouton doit tomber DANS la fenêtre livrée %s, vu %s" % [str(WINDOW), str(rect)])
    assert_true(MatchSession.view().is_empty(), "prérequis : aucune partie en cours")

    _mouse_click(vp, rect.get_center())
    await get_tree().process_frame
    assert_false(MatchSession.view().is_empty(),
        "un clic de souris à cet endroit doit démarrer la partie — pas seulement le signal")

func test_critere1_le_double_clic_de_souris_compose_le_plat_sur_l_ecran_de_planning():
    # Le geste central de la phase de planning. `item_activated` EST le
    # double-clic ; ce test part un cran plus bas, du bouton de la souris.
    var vp := _game_viewport()
    MatchSession.start_local(1.0, 1234)
    var shell: Control = (load(MATCH_SCENE) as PackedScene).instantiate()
    vp.add_child(shell)
    await get_tree().process_frame
    MatchSession._process(0.016)
    await get_tree().process_frame
    await get_tree().process_frame

    var screen: PlanningScreen = shell._screen
    assert_true(screen is PlanningScreen, "prérequis : l'écran de planning est monté")
    if not (screen is PlanningScreen):
        return

    _mouse_double_click(vp, _item_center(screen._catalog, 0))
    MatchSession._process(0.016)
    assert_eq(MatchSession.view()["you"]["ingredients"].size(), 1,
        "le double-clic de souris sur le catalogue doit ajouter l'ingrédient")

    await get_tree().process_frame
    _mouse_double_click(vp, _item_center(screen._actions, 0))
    MatchSession._process(0.016)
    assert_eq(MatchSession.view()["you"]["timeline"].size(), 1,
        "le double-clic de souris sur les actions doit remplir la timeline")

    await get_tree().process_frame
    _mouse_click(vp, screen._ready_btn.get_global_rect().get_center())
    MatchSession._process(0.016)
    assert_eq(_phase(), GameState.Phase.EXECUTION,
        "le clic de souris sur « %s » doit lancer l'exécution" % screen._ready_btn.text)

func test_critere1_le_duel_complet_du_lobby_au_verdict_se_joue_entierement_a_la_souris():
    # Le critère 1 mot pour mot, sans jamais émettre un signal d'interface. La
    # fenêtre racine est portée à la taille livrée : `change_scene_to_file` pose
    # la scène suivante sous la racine, pas dans un viewport local — le parcours
    # ne pouvait donc pas rester confiné dans un SubViewport.
    var root := get_tree().root
    root.size = WINDOW
    var lobby := _instantiate(LOBBY_SCENE)
    await get_tree().process_frame
    await get_tree().process_frame

    # --- Menu → lobby → partie ---
    _mouse_click(root, _find_button(lobby, "Partie locale (sans relais)").get_global_rect().get_center())
    await get_tree().process_frame
    await get_tree().process_frame
    var shell := get_tree().current_scene
    assert_not_null(shell, "le clic doit avoir fait basculer sur la scène de match")
    if shell == null:
        return
    assert_eq(shell.scene_file_path, MATCH_SCENE)

    # --- Planning ---
    MatchSession._process(0.016)
    await get_tree().process_frame
    await get_tree().process_frame
    var planning: PlanningScreen = shell._screen
    assert_true(planning is PlanningScreen, "la phase PLANNING monte l'écran de planning")
    if not (planning is PlanningScreen):
        return
    _mouse_double_click(root, _item_center(planning._catalog, 0))
    MatchSession._process(0.016)
    assert_eq(MatchSession.view()["you"]["ingredients"].size(), 1, "un ingrédient au panier")
    await get_tree().process_frame
    _mouse_double_click(root, _item_center(planning._actions, 0))
    MatchSession._process(0.016)
    assert_eq(MatchSession.view()["you"]["timeline"].size(), 1, "une action à la timeline")

    # --- Exécution ---
    await get_tree().process_frame
    _mouse_click(root, planning._ready_btn.get_global_rect().get_center())
    MatchSession._process(0.016)
    assert_eq(_phase(), GameState.Phase.EXECUTION, "les deux prêts → exécution")
    assert_true(shell._screen is ExecutionScreen, "l'écran d'exécution prend la place")

    # --- Jugement ---
    var guard := 0
    while _phase() != GameState.Phase.FINISHED and guard < 100000:
        MatchSession._process(1.0)
        guard += 1
    assert_lt(guard, 100000, "la partie doit atteindre FINISHED")
    assert_true(shell._screen is JudgmentScreen, "JUDGMENT / FINISHED montent le jugement")
    var verdict: String = (shell._screen as JudgmentScreen)._outcome.text
    assert_true(["VICTOIRE", "DÉFAITE", "ÉGALITÉ"].has(verdict),
        "un verdict doit être annoncé, vu « %s »" % verdict)

    # --- Retour au menu, à la souris lui aussi ---
    await get_tree().process_frame
    await get_tree().process_frame
    var back := _find_button(shell._screen, "Retour au menu")
    assert_not_null(back, "l'écran de jugement porte le retour au menu")
    if back == null:
        return
    var back_rect := back.get_global_rect()
    assert_true(root.get_visible_rect().encloses(back_rect),
        "le bouton de retour doit tomber dans la fenêtre livrée, vu %s" % str(back_rect))
    _mouse_click(root, back_rect.get_center())
    await get_tree().process_frame
    await get_tree().process_frame
    assert_eq(get_tree().current_scene.scene_file_path, LOBBY_SCENE,
        "le clic sur « Retour au menu » referme la boucle sur le lobby")

# =============================================================================
# Critère 1, moitié INVITÉ — ce que la section B de la checklist manuelle aurait
# vu, et qu'elle n'a pas vu : elle n'a pas été déroulée.
#
# Toute la traversée des écrans a été vérifiée côté HÔTE, dont la vue vient de
# `GameCore.get_view`. L'invité, lui, n'affiche que ce que son `Reconciler` a
# reconstitué de snapshots reçus. Un aiguillage de phase juste sur la vue hôte et
# faux sur la vue reconciliée laisserait la moitié des joueurs devant un écran
# figé, suite verte.
# =============================================================================

func test_critere1_l_invite_traverse_les_trois_ecrans_en_suivant_un_vrai_hote():
    var shell := _networked_shell("guest")
    var db := MatchSession.db()
    var wt := _transport()

    # Un hôte RÉEL, monté hors de MatchSession, dont chaque trame sortante est
    # réinjectée telle quelle dans le socket de l'invité. Rien n'est simulé du
    # côté qui compte : ce sont de vrais snapshots, sérialisés et désérialisés.
    var pair := InMemoryTransport.pair("host", "guest")
    var state := GameCore.start_match(db, db.match_config, 4242, ["host", "guest"])
    var host := NetSession.create_host(db, state, pair[0], "host", ["guest"])
    var link: InMemoryTransport = pair[1]
    link.message_received.connect(func(_from: String, msg: Dictionary):
        wt._dispatch(Protocol.serialize(msg)))

    host.host_resync()
    MatchSession._process(0.016)
    assert_true(shell._screen is PlanningScreen,
        "l'invité doit monter l'écran de planning sur la vue reconciliée")

    # Les deux prêts : celui de l'invité passe par le chemin d'un vrai message
    # d'Intention reçu par l'hôte.
    host._on_host_message("guest", Protocol.build_intent(1, {"type": Intents.SET_READY, "ready": true}))
    host.host_apply_local({"type": Intents.SET_READY, "ready": true})
    MatchSession._process(0.016)
    assert_eq(int(state.phase), GameState.Phase.EXECUTION, "prérequis : l'hôte est passé en exécution")
    assert_true(shell._screen is ExecutionScreen,
        "l'invité doit suivre l'hôte jusqu'à l'écran d'exécution")

    var guard := 0
    while int(state.phase) != GameState.Phase.FINISHED and guard < 100000:
        host.host_tick(1.0)
        guard += 1
    assert_lt(guard, 100000, "l'hôte doit atteindre FINISHED")
    MatchSession._process(0.016)
    assert_true(shell._screen is JudgmentScreen,
        "l'invité doit finir sur l'écran de jugement")
    var verdict: String = (shell._screen as JudgmentScreen)._outcome.text
    assert_true(["VICTOIRE", "DÉFAITE", "ÉGALITÉ"].has(verdict),
        "l'invité doit lire un verdict, vu « %s »" % verdict)
    (pair[0] as InMemoryTransport).close()

# =============================================================================
# Critère 2 — « déconnexion de l'invité : pause visible puis reprise dans la
# fenêtre 30 s ».
#
# Le critère 3 a été servi par un état VERROUILLÉ (`_ended`) qui va au-delà du
# bandeau prévu. Un verrou posé un cran trop tôt rendrait la pause terminale et
# ferait échouer ce critère-ci en silence : c'est le premier point vérifié.
# =============================================================================

func test_critere2_la_pause_n_est_pas_un_etat_terminal():
    var shell := _networked_shell("host")
    MatchSession._process(0.016)
    _transport()._dispatch('{"t":"peer_left"}')
    MatchSession._process(0.016)
    assert_false(shell.is_ended(),
        "une pause ne doit PAS poser le verrou de fin : il n'y aurait plus rien à reprendre")
    assert_true(shell._banner.text.contains("30 s"),
        "le bandeau doit annoncer la fenêtre de reconnexion, vu : %s" % shell._banner.text)
    assert_true(shell._screen is PlanningScreen, "l'écran de la phase reste en place")

func test_critere2_la_partie_reste_jouable_apres_la_reprise():
    # « Reprise » veut dire que la partie repart, pas qu'un bandeau change de
    # texte. Après le retour du pair, une Intention doit encore atteindre le cœur.
    var shell := _networked_shell("host")
    MatchSession._process(0.016)
    _transport()._dispatch('{"t":"peer_left"}')
    _transport()._dispatch('{"t":"peer_rejoined"}')
    MatchSession._process(0.016)
    assert_false(shell.is_ended(), "la reprise ne doit pas laisser la partie close")
    assert_eq(shell._banner.text, "guest est de retour.", "le retour est annoncé")

    MatchSession.submit(PlanningPresenter.add_ingredient("boeuf"))
    MatchSession._process(0.016)
    assert_eq(MatchSession.view()["you"]["ingredients"], ["boeuf"],
        "après la reprise, un geste du joueur doit encore atteindre le cœur")
    assert_true(shell._screen is PlanningScreen, "…et l'écran de la phase est toujours celui-là")

func test_critere2_la_reprise_rediffuse_l_etat_courant_a_l_invite():
    # Sans cette rediffusion, l'invité qui revient reste sur la vue qu'il avait
    # avant sa coupure : « reprise » à l'écran, partie figée en face.
    var _shell := _networked_shell("host")
    MatchSession._process(0.016)
    var before: int = MatchSession._session._tick_id
    _transport()._dispatch('{"t":"peer_left"}')
    assert_eq(MatchSession._session._tick_id, before,
        "la pause seule ne rediffuse rien : il n'y a personne pour écouter")
    _transport()._dispatch('{"t":"peer_rejoined"}')
    assert_gt(MatchSession._session._tick_id, before,
        "le retour du pair doit déclencher une rediffusion de l'état courant")

func test_critere2_l_expiration_de_la_fenetre_apres_la_pause_mene_a_l_ecran_de_fin():
    # La séquence complète du point C.1 → C.3 de la checklist manuelle, celle qui
    # n'a pas été déroulée : pause, puis expiration des 30 s côté relais. Aucun
    # test ne l'enchaînait — la pause et l'expiration étaient vérifiées séparément.
    var shell := _networked_shell("host")
    MatchSession._process(0.016)
    _transport()._dispatch('{"t":"peer_left"}')
    MatchSession._process(0.016)
    assert_false(shell.is_ended(), "prérequis : la pause n'a rien clos")

    _transport()._dispatch('{"t":"room_closed"}')
    for i in range(5):
        MatchSession._process(1.0)
    assert_true(shell.is_ended(), "l'expiration de la fenêtre doit clore la partie")
    assert_eq(shell._header.text, "PARTIE INTERROMPUE",
        "l'en-tête doit cesser d'afficher une phase et un minuteur")
    assert_null(_find_button(shell._screen, "Je suis prêt"),
        "l'écran de planning ne doit pas revenir : la partie n'est plus jouable")
    assert_not_null(_find_button(shell._screen, "Retour au menu"),
        "l'écran de fin doit offrir la sortie")

# =============================================================================
# Critère 3 — l'écran de fin est un ÉTAT, et il n'est posé que par une fin de
# session.
# =============================================================================

func test_critere3_le_verrou_de_fin_resiste_a_une_trame_de_pause_tardive():
    var shell := _networked_shell("guest")
    MatchSession._process(0.016)
    _transport()._dispatch('{"t":"host_left"}')
    assert_true(shell.is_ended(), "prérequis : la partie est close")
    _transport()._dispatch('{"t":"peer_left"}')
    _transport()._dispatch('{"t":"peer_rejoined"}')
    for i in range(3):
        MatchSession._process(1.0)
    assert_true(shell.is_ended(), "aucune trame ne doit rouvrir une partie close")
    assert_not_null(_find_button(shell._screen, "Retour au menu"),
        "l'écran de fin reste en place quoi qu'il arrive ensuite")
    assert_null(_find_button(shell._screen, "Je suis prêt"),
        "et l'écran de phase ne revient pas")

func test_critere3_le_verrou_ne_se_pose_pas_de_lui_meme():
    # Contre-épreuve : sans le verrou, les tests précédents passeraient aussi si
    # la coquille se déclarait terminée dès le départ.
    var shell := _networked_shell("host")
    for i in range(20):
        MatchSession._process(1.0)
    assert_false(shell.is_ended(),
        "une partie que rien n'interrompt ne doit jamais se déclarer terminée")
    assert_not_null(shell._screen, "…et elle affiche bien un écran de phase")

# =============================================================================
# Critère 5 — « docs/MANUAL-E2E.md mis à jour pour le client graphique ».
#
# Les sections B et C n'ont PAS été déroulées. Ce qu'elles décrivent ne peut donc
# être garanti que d'une seule façon automatique : en vérifiant que la checklist
# ne demande pas à l'opérateur de chercher des libellés qui n'existent plus. Une
# checklist jamais jouée est le premier document à dériver.
# =============================================================================

var _manual: String = ""

func _manual_text() -> String:
    if _manual == "":
        _manual = FileAccess.get_file_as_string(MANUAL_E2E)
    return _manual

func test_critere5_la_checklist_manuelle_couvre_le_client_graphique():
    assert_true(FileAccess.file_exists(MANUAL_E2E), "la checklist doit exister")
    var text := _manual_text()
    assert_true(text.contains("Couche de présentation"),
        "la checklist doit avoir une section dédiée au client graphique")
    for section in ["## A.", "## B.", "## C."]:
        assert_true(text.contains(section), "la section %s doit exister" % section)
    # Elle doit rester la checklist du client GRAPHIQUE, pas un doublon de
    # net_smoke.gd : les trois écrans du duel doivent y être nommés.
    for step in ["planning", "Exécution", "Jugement", "lobby"]:
        assert_true(text.contains(step), "la checklist doit passer par « %s »" % step)

func test_critere5_les_libelles_que_la_checklist_fait_chercher_existent_dans_le_code():
    # Chaque chaîne ci-dessous est citée par la checklist comme ce que
    # l'opérateur doit lire à l'écran. Si le code cesse de la produire, la
    # checklist devient un piège : l'opérateur cherche un texte absent et
    # conclut à une régression, ou pire, coche sans regarder.
    var text := _manual_text()
    var sources := ""
    for path in ["res://presentation/scenes/lobby.gd", "res://presentation/scenes/match.gd",
            "res://presentation/scenes/planning_screen.gd",
            "res://presentation/scenes/execution_screen.gd",
            "res://presentation/scenes/judgment_screen.gd"]:
        sources += FileAccess.get_file_as_string(path)
    var labels := [
        "Partie locale", "Créer une room", "Rejoindre", "Je suis prêt",
        "Retour au menu", "Quitter la partie", "Action refusée",
        "PARTIE INTERROMPUE", "s'est déconnecté — 30 s pour revenir…",
        "est de retour.", "L'adversaire ne s'est pas reconnecté",
        "L'hôte a quitté la partie.",
    ]
    var missing_from_doc: Array = []
    var missing_from_code: Array = []
    for label in labels:
        if not text.contains(label):
            missing_from_doc.append(label)
        if not sources.contains(label):
            missing_from_code.append(label)
    assert_eq(missing_from_doc.size(), 0,
        "la checklist doit faire chercher ces libellés : %s" % str(missing_from_doc))
    assert_eq(missing_from_code.size(), 0,
        "…et le code doit encore les produire : %s" % str(missing_from_code))

func test_critere5_la_checklist_dit_ce_qu_elle_exige_de_l_operateur():
    # Ce qui distingue une checklist honnête d'une case cochée : elle annonce
    # quelles sections demandent deux instances graphiques et le relais Node,
    # c'est-à-dire lesquelles ne peuvent PAS être déroulées seul.
    var text := _manual_text()
    assert_true(text.contains("aucun relais requis") or text.contains("sans relais"),
        "la section A doit dire qu'elle se déroule sans relais")
    assert_true(text.contains("deux instances"),
        "la checklist doit annoncer les sections qui demandent deux instances")
    assert_true(text.contains("npm start"),
        "…et la commande qui démarre le relais Node")

# =============================================================================
# Relevé de revue de food-wars-023 — « fermeture de socket : mesuré, pas de
# fuite ». La mesure d'origine a été faite avec une sonde depuis supprimée, et
# le test qui en reste appelle `leave()` sur un transport SANS session : c'est le
# cas le plus facile. Le chemin de jeu — celui que « Retour au menu » rend
# atteignable — a toujours une NetSession vivante, qui tient elle aussi le
# transport et dont les signaux sont branchés dessus. C'est CE cas qu'il fallait
# mesurer.
# =============================================================================

func test_revue023_leave_relache_le_transport_meme_avec_une_session_etablie():
    MatchSession.create_room(DEAD_URL)
    _transport()._dispatch('{"t":"room_ready","role":"host","seed":42,"opponent_id":"guest"}')
    assert_false(MatchSession.view().is_empty(), "prérequis : une vraie session est ouverte")
    var watcher := weakref(MatchSession._transport)
    assert_not_null(watcher.get_ref(), "prérequis : le transport est vivant")

    MatchSession.leave()
    assert_null(watcher.get_ref(),
        "avec une session vivante branchée dessus, leave() doit tout de même relâcher "
        + "sa dernière référence au transport — sinon le socket survit à la partie")
    assert_null(MatchSession._session, "et la session ne survit pas non plus")

func test_revue021_un_second_open_socket_relache_vraiment_le_transport_precedent():
    # Le relevé ne parlait pas de remplacement mais de SURVIE : « une NetSession
    # périmée continuer à tourner sur une socket périmée ». Vérifier que
    # `_transport` a changé ne dit rien du sort de l'ancien.
    MatchSession.create_room(DEAD_URL)
    _transport()._dispatch('{"t":"room_ready","role":"host","seed":42,"opponent_id":"guest"}')
    var watcher := weakref(MatchSession._transport)
    MatchSession.create_room(DEAD_URL)
    assert_null(watcher.get_ref(),
        "le transport de la partie précédente doit être détruit, pas seulement oublié")

# =============================================================================
# Relevé n°2 de la revue de food-wars-022 — le dimensionnement de l'écran de
# planning. La réserve (« les cinq colonnes sont peut-être coupées ») a été levée
# par une sonde de rendu supprimée depuis. On la remesure ici, dans la fenêtre
# réellement livrée, et on ajoute la contre-épreuve qui manquait : la mesure
# doit pouvoir échouer.
# =============================================================================

func _planning_in(frame: Vector2i) -> PlanningScreen:
    var sv := SubViewport.new()
    sv.size = frame
    sv.handle_input_locally = true
    add_child_autofree(sv)
    var shell: Control = (load(MATCH_SCENE) as PackedScene).instantiate()
    autofree(shell)
    sv.add_child(shell)
    await get_tree().process_frame
    MatchSession._process(0.016)
    await get_tree().process_frame
    await get_tree().process_frame
    return shell._screen as PlanningScreen

func _columns_of(screen: PlanningScreen) -> Array:
    return [["catalogue", screen._catalog], ["panier", screen._chosen],
        ["actions", screen._actions], ["timeline", screen._timeline],
        ["main", screen._hand]]

func test_revue022_l_ecran_de_planning_tient_entierement_dans_la_fenetre_livree():
    MatchSession.start_local(1.0, 1234)
    var screen: PlanningScreen = await _planning_in(WINDOW)
    assert_not_null(screen, "prérequis : l'écran de planning est monté")
    if screen == null:
        return
    # Le `Control` nu ne tient que par le SIZE_EXPAND_FILL du `_slot` : s'il
    # cessait de tenir, sa taille s'effondrerait au lieu de déborder.
    assert_eq(screen.size.x, float(WINDOW.x), "l'écran doit occuper toute la largeur")
    assert_gt(screen.size.y, 400.0, "…et l'essentiel de la hauteur, sinon il s'est effondré")

    var window_rect := Rect2(Vector2.ZERO, Vector2(WINDOW))
    for named in _columns_of(screen):
        var list: ItemList = named[1]
        assert_true(window_rect.encloses(list.get_global_rect()),
            "la colonne « %s » sort de la fenêtre : %s" % [named[0], str(list.get_global_rect())])
    # Les deux boutons du bas sont le vrai point de rupture d'un empilement
    # vertical trop haut : ce sont eux qui sortent en premier par le bas.
    assert_true(window_rect.encloses(screen._ready_btn.get_global_rect()),
        "« Je suis prêt » sort de la fenêtre : %s" % str(screen._ready_btn.get_global_rect()))

func test_revue022_la_mesure_des_colonnes_pourrait_echouer():
    # Contre-épreuve. Sans elle, le test précédent pourrait passer parce que la
    # géométrie n'est jamais calculée, et non parce qu'elle est juste. Dans une
    # fenêtre trop étroite, les colonnes DOIVENT déborder — c'est ce qui prouve
    # que la marge mesurée à 1152 px est une marge réelle, et mince.
    MatchSession.start_local(1.0, 1234)
    var narrow := Vector2i(700, 648)
    var screen: PlanningScreen = await _planning_in(narrow)
    assert_not_null(screen, "prérequis : l'écran de planning est monté")
    if screen == null:
        return
    var overflowing := 0
    for named in _columns_of(screen):
        var list: ItemList = named[1]
        if list.global_position.x + list.size.x > float(narrow.x) + 1.0:
            overflowing += 1
    assert_gt(overflowing, 0,
        "à %d px de large les colonnes doivent déborder : si elles tiennent aussi, "
        % narrow.x + "c'est que rien n'est mesuré")

# =============================================================================
# Relevé n°1 de la revue de food-wars-022 — le garde de frontière de
# `presentation/`. Il est vert. Un garde vert peut l'être parce qu'il ne trouve
# rien, ou parce qu'il ne cherche rien : on vérifie que son prédicat sait
# désigner un fautif.
# =============================================================================

const ENGINE_SYMBOLS := ["GameCore", "NetSession", "Protocol.", "Reconciler", "Transport"]

func _crosses_boundary(source: String) -> bool:
    for symbol in ENGINE_SYMBOLS:
        if source.contains(symbol):
            return true
    return false

func test_revue022_le_predicat_de_frontiere_sait_designer_un_fautif():
    assert_false(_crosses_boundary("extends Control\nfunc refresh(v): _l.text = str(v)"),
        "un écran qui ne parle qu'à la vue ne doit pas être signalé")
    for symbol in ENGINE_SYMBOLS:
        assert_true(_crosses_boundary("extends Control\nvar x = %s" % symbol),
            "le prédicat doit attraper « %s »" % symbol)
    # Et le fichier exempté doit bien être celui qui franchit : si `match_session.gd`
    # cessait de nommer le moteur, l'exemption couvrirait un fichier innocent et
    # le vrai franchisseur serait ailleurs, non gardé.
    assert_true(_crosses_boundary(
        FileAccess.get_file_as_string("res://presentation/match_session.gd")),
        "le seul fichier exempté doit être celui qui franchit réellement la frontière")
