extends GutTest

# Vérification INDÉPENDANTE du ticket food-wars-025 — « Contenu compilé absent :
# le jeu démarre sur un ContentDB vide et « Partie locale » casse en silence ».
# Écrit après coup, contre le correctif livré (592af63), sans reprendre les tests
# du correcteur (`tests/test_food_wars_025_contenu_absent.gd`).
#
# Cinq angles, chacun tiré du « Comportement attendu » du ticket :
#
#   A. REFUS SANS CASCADE. Partie locale, hôte et invité réseau refusent de
#      démarrer sur une ContentDB sans match_config. GUT 9.5 fait échouer tout
#      test qui déclenche une erreur runtime non déclarée (« Unexpected Errors ») :
#      chaque test qui n'appelle pas assert_push_error prouve donc, en plus de ses
#      assertions, l'absence de cascade. Les chemins sont pris sur le VRAI
#      singleton, avec les arguments exacts du lobby, pas seulement sur une
#      instance neuve du script.
#   B. UN MESSAGE LISIBLE ARRIVE À L'ÉCRAN : par session_ended, puis par le label
#      d'état du lobby, pour chacun des trois boutons de partie.
#   C. LE LOBBY AFFICHE UN ÉTAT EXPLICITE ET GRISE SES BOUTONS — et un vrai clic
#      de souris sur le bouton grisé ne lance rien.
#   D. AUCUNE RÉGRESSION avec un contenu valide : boutons actifs, partie locale,
#      hôte et invité réseau démarrent ; une session refusée se remet à jouer dès
#      qu'on lui donne du contenu.
#   E. LE DÉMARRAGE À FROID RÉEL : le _ready() de l'autoload sur le fichier de
#      production, dans ce processus ET dans un processus Godot neuf (sonde
#      tests/fixtures/sonde_demarrage_a_froid.gd). Ces tests suivent la condition
#      du poste : sans content/compiled/content.json ils figent l'état
#      « injouable », avec lui ils figent l'état jouable. Lancer la suite dans les
#      deux conditions.
#
# Plus les bords (F) : fichier corrompu, vide, illisible, JSON qui n'est pas un
# objet, contenu valide privé de match_config, contenu qui échoue à la
# validation, boot(null). Les fichiers de bord sont écrits sous user:// et
# effacés en after_all.

const LOBBY_SCENE := "res://presentation/scenes/lobby.tscn"
const MATCH_SESSION_SCRIPT := "res://presentation/match_session.gd"
const PROBE_SCRIPT := "res://tests/fixtures/sonde_demarrage_a_froid.gd"
const DEAD_URL := "ws://127.0.0.1:9"
const BUILD_HINT := "python scripts/build_content.py"
# Fichier présent mais illisible : relancer le build ne répare pas des droits
# (food-wars-034).
const PERMISSIONS_HINT := "droits de lecture"
const LOCAL_LABEL := "Partie locale (sans relais)"
const CREATE_LABEL := "Créer une room"
const JOIN_LABEL := "Rejoindre"
const EDGE_DIR := "user://food_wars_025_verification"
const WINDOW := Vector2i(1152, 648)

var _prod_db: ContentDB = null
var _rec: Dictionary = {}
var _rec_callables: Array = []

func before_all():
    # Le singleton est partagé par tout le run : on rend son état de boot intact.
    _prod_db = MatchSession.db()
    DirAccess.make_dir_recursive_absolute(EDGE_DIR)

func after_each():
    _disconnect_singleton()
    MatchSession.leave()
    var tree := get_tree()
    if tree.current_scene != null:
        var cs := tree.current_scene
        tree.current_scene = null
        cs.get_parent().remove_child(cs)
        cs.free()

func after_all():
    MatchSession.boot(_prod_db)
    var dir := DirAccess.open(EDGE_DIR)
    if dir != null:
        for f in dir.get_files():
            var p := EDGE_DIR.path_join(f)
            FileAccess.set_unix_permissions(p, 420)
            DirAccess.remove_absolute(p)
        DirAccess.remove_absolute(EDGE_DIR)

# =============================================================================
# Utilitaires
# =============================================================================

func _fresh_session() -> Node:
    var ms = load(MATCH_SESSION_SCRIPT).new()
    autofree(ms)
    return ms

func _record(ms: Node) -> Dictionary:
    var rec := {"ended": [], "started": []}
    ms.session_ended.connect(func(r: String): rec["ended"].append(r))
    ms.match_started.connect(func(h: bool): rec["started"].append(h))
    return rec

# Enregistreur sur le singleton, débranché en after_each pour ne pas fuir d'un
# test à l'autre (le singleton survit à tout le run).
func _record_singleton() -> Dictionary:
    _rec = {"ended": [], "started": []}
    var on_end := func(r: String): _rec["ended"].append(r)
    var on_start := func(h: bool): _rec["started"].append(h)
    MatchSession.session_ended.connect(on_end)
    MatchSession.match_started.connect(on_start)
    _rec_callables = [on_end, on_start]
    return _rec

func _disconnect_singleton() -> void:
    if _rec_callables.size() == 2:
        MatchSession.session_ended.disconnect(_rec_callables[0])
        MatchSession.match_started.disconnect(_rec_callables[1])
    _rec_callables = []

func _find_button(root: Node, label: String) -> Button:
    for c in root.get_children():
        if c is Button and (c as Button).text == label:
            return c
        var found := _find_button(c, label)
        if found != null:
            return found
    return null

func _lobby() -> Control:
    var node: Control = (load(LOBBY_SCENE) as PackedScene).instantiate()
    add_child_autofree(node)
    return node

func _room_ready(ms: Node, role: String) -> void:
    var opponent := "guest" if role == "host" else "host"
    ms._transport._dispatch('{"t":"room_ready","role":"%s","seed":4242,"opponent_id":"%s"}'
        % [role, opponent])

func _write_edge(name: String, text: String) -> String:
    var path := EDGE_DIR.path_join(name)
    var f := FileAccess.open(path, FileAccess.WRITE)
    f.store_string(text)
    f.close()
    return path

# Un message est « lisible par un humain qui vient de cloner le dépôt » s'il dit
# ce qui manque, comment le réparer, et ne trahit aucune trace d'erreur moteur.
func _assert_human_readable(reason: String, what: String, hint: String = BUILD_HINT) -> void:
    assert_true(reason.begins_with("contenu absent : "),
        "%s : la raison commence par « contenu absent : », vu « %s »" % [what, reason])
    assert_true(reason.contains(hint),
        "%s : la raison dit quoi lancer, vu « %s »" % [what, reason])
    for leak in ["Nil", "SCRIPT ERROR", "Invalid access", "<null>", "[\"", "<Object"]:
        assert_false(reason.contains(leak),
            "%s : aucune trace moteur (« %s ») dans « %s »" % [what, leak, reason])

func _assert_refused_once(rec: Dictionary, what: String, hint: String = BUILD_HINT) -> void:
    assert_eq(rec["started"], [], "%s : aucune partie ne démarre" % what)
    assert_eq(rec["ended"].size(), 1, "%s : exactement un session_ended" % what)
    if rec["ended"].size() == 1:
        _assert_human_readable(String(rec["ended"][0]), what, hint)

func _assert_nothing_running(ms: Node, what: String) -> void:
    assert_eq(ms.view(), {}, "%s : aucune session ouverte" % what)
    assert_null(ms._transport, "%s : aucun transport ne reste ouvert" % what)
    assert_null(ms._session, "%s : aucune NetSession" % what)
    assert_false(ms.is_host(), "%s : pas d'hôte fantôme" % what)
    # La boucle de frame doit rester inerte : c'est elle qui ferait exploser
    # GameCore si un état à moitié démarré traînait.
    for i in 5:
        ms._process(0.25)

# =============================================================================
# A. Refus sans contenu, sans cascade d'erreurs — sur le VRAI singleton
# =============================================================================

func test_A_sans_contenu_la_partie_locale_du_singleton_refuse_sans_cascade():
    # L'appel exact du lobby (_on_local_pressed) : start_local(6.0), graine aléatoire.
    MatchSession.boot(ContentDB.new())
    var rec := _record_singleton()
    MatchSession.start_local(6.0)
    _assert_refused_once(rec, "partie locale")
    _assert_nothing_running(MatchSession, "partie locale")

func test_A_sans_contenu_l_hote_reseau_du_singleton_refuse_avant_le_relais():
    MatchSession.boot(ContentDB.new())
    var rec := _record_singleton()
    MatchSession.create_room(DEAD_URL)
    _assert_refused_once(rec, "créer une room")
    _assert_nothing_running(MatchSession, "créer une room")

func test_A_sans_contenu_l_invite_reseau_du_singleton_refuse_avant_le_relais():
    MatchSession.boot(ContentDB.new())
    var rec := _record_singleton()
    MatchSession.join_room("WOK7", DEAD_URL)
    _assert_refused_once(rec, "rejoindre une room")
    _assert_nothing_running(MatchSession, "rejoindre une room")

func test_A_contenu_perdu_apres_l_ouverture_hote_et_invite_refusent_au_room_ready():
    # _on_room_ready : le chemin du ticket côté réseau (« casserait identiquement
    # dès que le relais apparie deux joueurs »). On ouvre avec du contenu, on le
    # retire, puis le relais apparie.
    for role in ["host", "guest"]:
        var ms := _fresh_session()
        ms.boot(MatchContent.db())
        if role == "host":
            ms.create_room(DEAD_URL)
        else:
            ms.join_room("WOK7", DEAD_URL)
        assert_not_null(ms._transport, "%s : prérequis, le socket est ouvert" % role)
        ms.boot(ContentDB.new())
        var rec := _record(ms)
        _room_ready(ms, role)
        _assert_refused_once(rec, "room_ready " + role)
        _assert_nothing_running(ms, "room_ready " + role)

func test_A_refus_repetes_sans_accumulation_d_etat():
    # Un utilisateur qui insiste : chaque tentative est refusée une fois, proprement.
    var ms := _fresh_session()
    ms.boot(ContentDB.new())
    var rec := _record(ms)
    ms.start_local(6.0)
    ms.create_room(DEAD_URL)
    ms.join_room("WOK7", DEAD_URL)
    ms.start_local(1.0, 3)
    assert_eq(rec["started"], [])
    assert_eq(rec["ended"].size(), 4, "un refus par tentative, ni plus ni moins")
    _assert_nothing_running(ms, "après quatre tentatives")

# =============================================================================
# B. Un message lisible arrive à l'écran (session_ended → label du lobby)
# =============================================================================

func test_B_chaque_bouton_du_lobby_relaie_le_refus_jusqu_au_label():
    # Les boutons sont grisés, mais on vérifie que, même pressés (le signal que le
    # geste émettrait), le refus remonte en clair au label et rien ne démarre.
    MatchSession.boot(ContentDB.new())
    for label in [LOCAL_LABEL, CREATE_LABEL, JOIN_LABEL]:
        var lobby := _lobby()
        var btn := _find_button(lobby, label)
        assert_not_null(btn, label)
        if btn == null:
            continue
        btn.pressed.emit()
        var text: String = lobby._status.text
        assert_true(text.begins_with("Session terminée : contenu absent : "),
            "« %s » : le label annonce le refus, vu « %s »" % [label, text])
        assert_true(text.contains(BUILD_HINT), "« %s » : le label dit quoi lancer" % label)
        assert_false(text.contains("Connexion au relais"),
            "« %s » : le label ne reste pas sur une attente qui n'aboutira pas" % label)
        assert_eq(MatchSession.view(), {}, "« %s » : aucune session ouverte" % label)
        assert_null(MatchSession._transport, "« %s » : aucun socket ouvert" % label)
        lobby.free()

func test_B_le_diagnostic_de_boot_nomme_le_fichier_manquant():
    var ms := _fresh_session()
    ms.boot_from_file("res://content/compiled/absent_025.json")
    assert_push_error("Contenu injouable")
    var rec := _record(ms)
    ms.start_local(6.0)
    _assert_refused_once(rec, "boot sur fichier absent")
    if rec["ended"].size() == 1:
        assert_true(String(rec["ended"][0]).contains("res://content/compiled/absent_025.json"),
            "le chemin manquant est cité : %s" % rec["ended"][0])

# =============================================================================
# C. Le lobby sans contenu : état explicite, boutons de partie désactivés
# =============================================================================

func test_C_le_lobby_sans_contenu_affiche_un_etat_explicite_des_l_affichage():
    MatchSession.boot(ContentDB.new())
    var lobby := _lobby()
    var text: String = lobby._status.text
    assert_true(text.begins_with("Contenu introuvable : "), "vu « %s »" % text)
    assert_true(text.contains(BUILD_HINT), "le lobby dit quoi lancer, vu « %s »" % text)
    for label in [LOCAL_LABEL, CREATE_LABEL, JOIN_LABEL]:
        var b := _find_button(lobby, label)
        assert_not_null(b, label)
        if b != null:
            assert_true(b.disabled, "« %s » doit être désactivé" % label)

func test_C_un_vrai_clic_de_souris_sur_le_bouton_grise_ne_lance_rien():
    MatchSession.boot(ContentDB.new())
    var rec := _record_singleton()
    var sv := SubViewport.new()
    sv.size = WINDOW
    sv.handle_input_locally = true
    add_child_autofree(sv)
    var lobby: Control = (load(LOBBY_SCENE) as PackedScene).instantiate()
    sv.add_child(lobby)
    await get_tree().process_frame
    await get_tree().process_frame
    var btn := _find_button(lobby, LOCAL_LABEL)
    var status_before: String = lobby._status.text
    var pos := btn.get_global_rect().get_center()
    for pressed in [true, false]:
        var ev := InputEventMouseButton.new()
        ev.button_index = MOUSE_BUTTON_LEFT
        ev.pressed = pressed
        ev.position = pos
        ev.global_position = pos
        sv.push_input(ev)
    await get_tree().process_frame
    assert_eq(rec["ended"].size(), 0, "le bouton grisé n'émet rien")
    assert_eq(rec["started"], [])
    assert_eq(lobby._status.text, status_before, "le diagnostic reste affiché")
    assert_eq(MatchSession.view(), {})

# =============================================================================
# D. Contenu valide : aucune régression
# =============================================================================

func test_D_avec_contenu_le_lobby_garde_ses_boutons_actifs_et_un_label_vide():
    MatchSession.boot(MatchContent.db())
    var lobby := _lobby()
    assert_eq(lobby._status.text, "")
    for label in [LOCAL_LABEL, CREATE_LABEL, JOIN_LABEL]:
        var b := _find_button(lobby, label)
        assert_not_null(b, label)
        if b != null:
            assert_false(b.disabled, "« %s » reste cliquable" % label)

func test_D_avec_contenu_la_partie_locale_du_singleton_demarre():
    MatchSession.boot(MatchContent.db())
    var rec := _record_singleton()
    MatchSession.start_local(6.0)
    assert_eq(rec["started"], [true], "match_started(hôte) émis une fois")
    assert_eq(rec["ended"], [], "aucun refus")
    MatchSession._process(0.016)
    assert_false(MatchSession.view().is_empty(), "une vue de partie existe")
    assert_eq(int(MatchSession.view().get("phase", -1)), GameState.Phase.PLANNING,
        "la partie démarre en planning")

func test_D_avec_contenu_le_bouton_local_du_lobby_lance_la_partie():
    MatchSession.boot(MatchContent.db())
    var rec := _record_singleton()
    var lobby := _lobby()
    _find_button(lobby, LOCAL_LABEL).pressed.emit()
    assert_eq(rec["started"], [true])
    assert_eq(rec["ended"], [])
    assert_true(lobby._status.text.begins_with("Match démarré"), "vu « %s »" % lobby._status.text)
    # Le lobby a demandé le changement de scène (différé) : on le laisse se faire,
    # after_each démonte la scène de match.
    await get_tree().process_frame
    await get_tree().process_frame

func test_D_avec_contenu_hote_et_invite_reseau_demarrent():
    for role in ["host", "guest"]:
        var ms := _fresh_session()
        ms.boot(MatchContent.db())
        var rec := _record(ms)
        if role == "host":
            ms.create_room(DEAD_URL)
        else:
            ms.join_room("WOK7", DEAD_URL)
        assert_eq(rec["ended"], [], "%s : ouverture acceptée" % role)
        _room_ready(ms, role)
        assert_eq(rec["started"], [role == "host"], "%s : match_started émis" % role)
        assert_eq(rec["ended"], [], "%s : aucun refus" % role)
        assert_not_null(ms._session, "%s : une NetSession existe" % role)
        if role == "host":
            assert_false(ms.view().is_empty(), "l'hôte a une vue de partie")
        ms.leave()

func test_D_une_session_refusee_rejoue_des_qu_elle_a_du_contenu():
    var ms := _fresh_session()
    ms.boot(ContentDB.new())
    var rec := _record(ms)
    ms.start_local(6.0)
    assert_eq(rec["ended"].size(), 1, "prérequis : refus")
    ms.boot(MatchContent.db())
    assert_true(ms.content_ready())
    ms.start_local(1.0, 11)
    assert_eq(rec["started"], [true], "le refus ne laisse aucun verrou derrière lui")
    assert_eq(rec["ended"].size(), 1, "pas de second refus")
    ms.leave()

func test_D_un_contenu_valide_relu_depuis_un_fichier_json_est_jouable():
    # Le même contenu que la fixture, mais passé par le chemin fichier (JSON → les
    # entiers deviennent des flottants) : boot_from_file ne doit pas le déclarer
    # injouable.
    var path := _write_edge("valide.json", JSON.stringify(ValidContent.make()))
    var ms := _fresh_session()
    ms.boot_from_file(path)
    assert_true(ms.content_ready(), "problème : %s" % ms.content_problem())
    assert_eq(ms.content_problem(), "")
    var rec := _record(ms)
    ms.start_local(1.0, 5)
    assert_eq(rec["started"], [true])
    ms.leave()

# =============================================================================
# E. Démarrage à froid réel (suit la condition du poste : lancer dans les deux)
# =============================================================================

func _production_content_present() -> bool:
    return FileAccess.file_exists(GameContent.CONTENT_PATH)

func test_E_le_ready_reel_charge_le_fichier_de_production():
    # Le vrai _ready() de l'autoload, et non boot() : on met le nœud dans l'arbre.
    var ms = load(MATCH_SESSION_SCRIPT).new()
    add_child_autofree(ms)
    var rec := _record(ms)
    if _production_content_present():
        assert_true(ms.content_ready(), "contenu compilé présent : %s" % ms.content_problem())
        ms.start_local(1.0, 9)
        assert_eq(rec["started"], [true], "le contenu de production se joue")
        assert_eq(rec["ended"], [])
        ms._process(0.016)
        assert_false(ms.view().is_empty())
        ms.leave()
    else:
        assert_push_error("Contenu injouable")
        assert_false(ms.content_ready(), "clone frais : contenu injouable")
        assert_true(ms.content_problem().contains("fichier introuvable : " + GameContent.CONTENT_PATH),
            "la raison du chargeur survit : %s" % ms.content_problem())
        ms.start_local(6.0)
        _assert_refused_once(rec, "clone frais")
        _assert_nothing_running(ms, "clone frais")

func test_E_l_etat_de_boot_du_singleton_correspond_au_poste():
    # La db que l'autoload a produite au lancement de la suite, réinjectée telle
    # quelle : le singleton doit en garder le diagnostic.
    MatchSession.boot(_prod_db)
    var lobby := _lobby()
    if _production_content_present():
        assert_true(MatchSession.content_ready())
        assert_eq(lobby._status.text, "")
        assert_false(_find_button(lobby, LOCAL_LABEL).disabled)
    else:
        assert_false(MatchSession.content_ready())
        assert_true(lobby._status.text.begins_with(
            "Contenu introuvable : fichier introuvable : " + GameContent.CONTENT_PATH),
            "vu « %s »" % lobby._status.text)
        assert_true(_find_button(lobby, LOCAL_LABEL).disabled)

func test_E_demarrage_a_froid_dans_un_processus_godot_neuf():
    # Un vrai lancement : nouveau processus, autoload qui fait son _ready() sans
    # aucune injection, lobby ouvert, « Partie locale » pressée, 30 frames.
    var out: Array = []
    var args := ["--headless", "--path", ProjectSettings.globalize_path("res://"),
        "-s", PROBE_SCRIPT]
    var code := OS.execute(OS.get_executable_path(), args, out, true)
    var sortie: String = "\n".join(out)
    assert_eq(code, 0, "la sonde se termine proprement :\n%s" % sortie)
    assert_true(sortie.contains("SONDE fin"), "la sonde va au bout :\n%s" % sortie)
    assert_false(sortie.contains("SCRIPT ERROR"), "aucune erreur de script :\n%s" % sortie)
    assert_false(sortie.contains("Invalid access"), "aucun accès sur Nil :\n%s" % sortie)
    if _production_content_present():
        assert_true(sortie.contains("SONDE content_ready=true"), sortie)
        assert_true(sortie.contains("SONDE bouton_local_desactive=false"), sortie)
        assert_true(sortie.contains("SONDE match_started=1"), sortie)
        assert_true(sortie.contains("SONDE vue_vide=false"), sortie)
        assert_false(sortie.contains("Contenu injouable"), sortie)
    else:
        assert_true(sortie.contains("ERROR: Contenu injouable"),
            "l'échec reste visible en console :\n%s" % sortie)
        assert_true(sortie.contains("SONDE content_ready=false"), sortie)
        assert_true(sortie.contains("SONDE lobby_status=Contenu introuvable : fichier introuvable"), sortie)
        assert_true(sortie.contains("SONDE bouton_local_desactive=true"), sortie)
        assert_true(sortie.contains("SONDE status_apres_clic=Session terminée : contenu absent"), sortie)
        assert_true(sortie.contains("SONDE session_ended=1"), sortie)
        assert_true(sortie.contains("SONDE match_started=0"), sortie)
        assert_true(sortie.contains("SONDE vue_vide=true"), sortie)

# =============================================================================
# F. Bords : contenu présent mais illisible, ou lisible mais injouable
# =============================================================================

# Un fichier de bord → le chargeur échoue, la session refuse, le lobby le dit.
func _assert_edge_refused(path: String, expected_reason: String) -> void:
    var ms := _fresh_session()
    ms.boot_from_file(path)
    assert_push_error("Contenu injouable")
    assert_false(ms.content_ready(), "%s : injouable" % path)
    assert_true(ms.content_problem().contains(expected_reason),
        "%s : raison « %s » attendue, vu « %s »" % [path, expected_reason, ms.content_problem()])
    var rec := _record(ms)
    ms.start_local(6.0)
    _assert_refused_once(rec, path)
    ms.create_room(DEAD_URL)
    assert_null(ms._transport, "%s : pas de socket ouvert" % path)
    _assert_nothing_running(ms, path)

func test_F_fichier_json_corrompu():
    _assert_edge_refused(_write_edge("corrompu.json", '{"ingredients": [ {"id": "tom'),
        "JSON invalide")

func test_F_fichier_vide():
    _assert_edge_refused(_write_edge("vide.json", ""), "JSON invalide")

func test_F_json_qui_n_est_pas_un_objet():
    _assert_edge_refused(_write_edge("tableau.json", "[1, 2, 3]"), "JSON invalide")

func test_F_contenu_valide_sans_match_config():
    var raw := ValidContent.make()
    raw.erase("match_config")
    _assert_edge_refused(_write_edge("sans_match_config.json", JSON.stringify(raw)),
        "match_config manquant")

func test_F_match_config_qui_n_est_pas_un_objet():
    var raw := ValidContent.make()
    raw["match_config"] = 42
    _assert_edge_refused(_write_edge("match_config_scalaire.json", JSON.stringify(raw)),
        "match_config invalide")

func test_F_match_config_present_mais_contenu_invalide():
    # match_config non nul, mais le chargeur a relevé une erreur de validation :
    # le contenu est déclaré injouable, la garde ne se contente pas de la nullité.
    var raw := ValidContent.make()
    raw["ingredients"][0]["cost"] = -3
    _assert_edge_refused(_write_edge("cout_negatif.json", JSON.stringify(raw)),
        "cost negatif")

func test_F_fichier_present_mais_illisible():
    var path := _write_edge("illisible.json", JSON.stringify(ValidContent.make()))
    FileAccess.set_unix_permissions(path, 0)
    var probe := FileAccess.open(path, FileAccess.READ)
    if probe != null:
        probe.close()
        FileAccess.set_unix_permissions(path, 420)
        pending("le compte courant lit malgré chmod 000 (root ?) : cas non reproductible ici")
        return
    var ms := _fresh_session()
    ms.boot_from_file(path)
    # GameContent signale l'échec en console.
    assert_push_error("Contenu injouable")
    assert_false(ms.content_ready(), "fichier illisible : injouable")
    # La raison parle de lecture, pas de JSON, et propose de vérifier les droits
    # plutôt que de relancer le build (food-wars-034).
    assert_true(ms.content_problem().contains("lecture impossible : " + path),
        "fichier illisible : raison de lecture attendue, vu « %s »" % ms.content_problem())
    assert_false(ms.content_problem().contains("JSON"),
        "fichier illisible : pas « JSON invalide », vu « %s »" % ms.content_problem())
    var rec := _record(ms)
    ms.start_local(6.0)
    _assert_refused_once(rec, "fichier illisible", PERMISSIONS_HINT)
    _assert_nothing_running(ms, "fichier illisible")
    FileAccess.set_unix_permissions(path, 420)

func test_F_boot_null_refuse_sans_planter():
    var ms := _fresh_session()
    ms.boot(null)
    assert_false(ms.content_ready())
    assert_true(ms.content_problem().contains(BUILD_HINT))
    var rec := _record(ms)
    ms.start_local(6.0)
    _assert_refused_once(rec, "boot(null)")
    _assert_nothing_running(ms, "boot(null)")
