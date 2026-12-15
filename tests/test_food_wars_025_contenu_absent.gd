extends GutTest

# Régression du ticket food-wars-025 : « Contenu compilé absent : le jeu démarre
# sur un ContentDB vide et « Partie locale » casse en silence ».
#
# `content/compiled/` est gitignoré : sur un clone frais, l'autoload MatchSession
# démarre sur la ContentDB VIDE que rend ContentLoader (match_config == null).
# C'est le premier état de tout nouveau poste : il doit être diagnostiqué, pas
# planter. GUT 9.5 fait échouer tout test qui déclenche une erreur runtime non
# déclarée : la simple absence de cascade dans GameCore est donc vérifiée par
# chacun des tests ci-dessous.
#
# Deux étages de défense, tous deux en presentation/ (core/ reste pur et non
# défensif) :
#   * MatchSession refuse de démarrer une partie sans contenu jouable et le dit
#     par session_ended ;
#   * le lobby affiche d'emblée un état explicite et grise les boutons de partie.

const LOBBY_SCENE := "res://presentation/scenes/lobby.tscn"
const MATCH_SESSION_SCRIPT := "res://presentation/match_session.gd"
const DEAD_URL := "ws://127.0.0.1:9"
const BUILD_HINT := "python scripts/build_content.py"

var _prod_db: ContentDB = null

func before_all():
    # Le singleton est partagé par tout le run : on rend son état de boot intact.
    _prod_db = MatchSession.db()

func after_each():
    MatchSession.leave()

func after_all():
    MatchSession.boot(_prod_db)

# --- utilitaires ---

# Exactement ce que _ready() produit sans content.json.
func _session_sans_contenu() -> Node:
    var ms = load(MATCH_SESSION_SCRIPT).new()
    autofree(ms)
    ms.boot(ContentDB.new())
    return ms

func _record_signals(ms: Node) -> Dictionary:
    var rec := {"ended": [], "started": []}
    ms.session_ended.connect(func(r: String): rec["ended"].append(r))
    ms.match_started.connect(func(h: bool): rec["started"].append(h))
    return rec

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

# --- MatchSession : l'état « injouable » est porté et interrogeable ---

func test_une_contentdb_vide_est_declaree_injouable():
    var ms := _session_sans_contenu()
    assert_false(ms.content_ready(), "pas de match_config → pas de partie possible")
    assert_true(ms.content_problem().contains(BUILD_HINT),
        "le diagnostic dit quoi faire à quelqu'un qui vient de cloner le dépôt, vu : %s" % ms.content_problem())

func test_le_contenu_de_la_fixture_est_declare_jouable():
    var ms = load(MATCH_SESSION_SCRIPT).new()
    autofree(ms)
    ms.boot(MatchContent.db())
    assert_true(ms.content_ready())
    assert_eq(ms.content_problem(), "")

func test_l_echec_de_chargement_du_boot_est_conserve_dans_le_diagnostic():
    # _ready() sur un fichier absent : la raison précise du chargeur ne doit plus
    # se perdre entre GameContent et l'écran.
    var ms = load(MATCH_SESSION_SCRIPT).new()
    autofree(ms)
    ms.boot_from_file("res://content/compiled/inexistant.json")
    assert_push_error("Contenu injouable")
    assert_false(ms.content_ready())
    assert_string_contains(ms.content_problem(), "fichier introuvable")

func test_reinjecter_la_db_du_boot_rend_aussi_son_diagnostic():
    # Les suites d'écrans injectent la fixture puis rendent la db de boot par
    # boot(_prod_db) : le diagnostic ne doit pas s'effacer au passage.
    var ms = load(MATCH_SESSION_SCRIPT).new()
    autofree(ms)
    ms.boot_from_file("res://content/compiled/inexistant.json")
    assert_push_error("Contenu injouable")
    var boot_db: ContentDB = ms.db()
    ms.boot(MatchContent.db())
    assert_true(ms.content_ready())
    ms.boot(boot_db)
    assert_false(ms.content_ready())
    assert_string_contains(ms.content_problem(), "fichier introuvable")

# --- MatchSession : partie locale refusée proprement ---

func test_partie_locale_sans_contenu_refuse_sans_cascade_d_erreurs():
    var ms := _session_sans_contenu()
    var rec := _record_signals(ms)
    ms.start_local(1.0, 1)
    assert_eq(rec["started"], [], "aucune partie ne démarre")
    assert_eq(rec["ended"].size(), 1, "un seul session_ended, explicite")
    if rec["ended"].size() == 1:
        assert_string_contains(String(rec["ended"][0]), "contenu absent")
        assert_string_contains(String(rec["ended"][0]), BUILD_HINT)
    assert_eq(ms.view(), {}, "aucune session n'est ouverte")
    assert_false(ms.is_host())
    assert_null(ms._transport, "aucun transport ne reste ouvert")
    ms._process(0.016)     # la boucle de frame reste inerte

# --- MatchSession : chemin réseau refusé proprement ---

func test_creer_ou_rejoindre_une_room_sans_contenu_refuse_avant_le_relais():
    for create in [true, false]:
        var ms := _session_sans_contenu()
        var rec := _record_signals(ms)
        if create:
            ms.create_room(DEAD_URL)
        else:
            ms.join_room("WOK7", DEAD_URL)
        assert_null(ms._transport,
            "on n'occupe pas une room du relais pour une partie impossible")
        assert_eq(rec["ended"].size(), 1)
        if rec["ended"].size() == 1:
            assert_string_contains(String(rec["ended"][0]), "contenu absent")

func test_room_ready_hote_sans_contenu_refuse_sans_cascade_d_erreurs():
    # Le contenu devient injouable entre l'ouverture du socket et l'appariement :
    # _on_room_ready doit garder sa propre garde avant GameCore.start_match.
    var ms = load(MATCH_SESSION_SCRIPT).new()
    autofree(ms)
    ms.boot(MatchContent.db())
    ms.create_room(DEAD_URL)
    ms.boot(ContentDB.new())
    var rec := _record_signals(ms)
    ms._transport._dispatch('{"t":"room_ready","role":"host","seed":4242,"opponent_id":"guest"}')
    assert_eq(rec["started"], [], "aucune partie ne démarre côté hôte")
    assert_eq(rec["ended"].size(), 1)
    if rec["ended"].size() == 1:
        assert_string_contains(String(rec["ended"][0]), "contenu absent")
    assert_eq(ms.view(), {})
    assert_null(ms._transport, "le socket est relâché : le pair n'attend pas un hôte fantôme")
    ms._process(0.016)

func test_room_ready_invite_sans_contenu_refuse_aussi():
    var ms = load(MATCH_SESSION_SCRIPT).new()
    autofree(ms)
    ms.boot(MatchContent.db())
    ms.join_room("WOK7", DEAD_URL)
    ms.boot(ContentDB.new())
    var rec := _record_signals(ms)
    ms._transport._dispatch('{"t":"room_ready","role":"guest","seed":4242,"opponent_id":"host"}')
    assert_eq(rec["started"], [], "un invité sans contenu ne saurait rien afficher")
    assert_eq(rec["ended"].size(), 1)
    assert_eq(ms.view(), {})

# --- Lobby : diagnostic visible dès l'affichage ---

func test_le_lobby_sans_contenu_affiche_un_etat_explicite_et_grise_les_boutons():
    MatchSession.boot(ContentDB.new())
    var lobby := _lobby()
    assert_string_contains(lobby._status.text, "Contenu introuvable")
    assert_string_contains(lobby._status.text, BUILD_HINT)
    for label in ["Partie locale (sans relais)", "Créer une room", "Rejoindre"]:
        var b := _find_button(lobby, label)
        assert_not_null(b, label)
        if b != null:
            assert_true(b.disabled, "« %s » doit être désactivé sans contenu" % label)

func test_le_lobby_avec_contenu_garde_ses_boutons_actifs():
    MatchSession.boot(MatchContent.db())
    var lobby := _lobby()
    assert_eq(lobby._status.text, "")
    for label in ["Partie locale (sans relais)", "Créer une room", "Rejoindre"]:
        var b := _find_button(lobby, label)
        assert_not_null(b, label)
        if b != null:
            assert_false(b.disabled, "« %s » reste cliquable" % label)

func test_le_refus_de_la_session_arrive_jusqu_au_label_du_lobby():
    # Le scénario exact du ticket : clic sur « Partie locale » (le signal que le
    # geste émettrait, même si le bouton est grisé) sur une ContentDB vide.
    MatchSession.boot(ContentDB.new())
    var lobby := _lobby()
    _find_button(lobby, "Partie locale (sans relais)").pressed.emit()
    assert_string_contains(lobby._status.text, "Session terminée : contenu absent")
    assert_eq(MatchSession.view(), {}, "le singleton n'a ouvert aucune session")
