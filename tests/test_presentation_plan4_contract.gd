extends GutTest

# Vérification exécutable du ticket food-wars-020 — « Design + plan de la couche
# présentation ». Le livrable est documentaire (une spec + un plan) : il n'y a pas
# de code de production à couvrir. Ce fichier encode donc les quatre critères
# d'acceptation du ticket…
#
#   1. la spec existe et couvre arbre de scènes / view-model → UI / UI → Intentions
#   2. la décision autoload vs pilotage manuel est prise ET justifiée
#   3. le plan existe et est découpé task-par-task
#   4. core/ reste pur : aucun Node, aucun get_tree(), aucun .tscn
#
# …plus le contrat que le plan prend sur le code déjà livré. Un plan qui appelle
# des symboles inexistants échoue à l'implémentation : ces tests le font échouer
# tout de suite, et resteront le garde-fou si core/ ou net/ dérivent avant que
# les tickets 021-024 ne soient déroulés.

const SPEC_PATH := "res://docs/superpowers/specs/2026-08-02-food-wars-presentation-design.md"
const PLAN_PATH := "res://docs/superpowers/plans/2026-08-02-food-wars-plan4-couche-presentation.md"
const COMPILED_CONTENT_PATH := "res://content/compiled/content.json"

# Effectif de la suite AVANT tout fichier de vérification, c'est-à-dire l'état livré
# par les tickets 001 à 019. C'est la seule constante de comptage légitime ici : elle
# décrit du code déjà figé, pas les fichiers de vérification, dont l'effectif est
# mesuré à l'exécution.
const REFERENCE_TESTS := 129

# Fichiers de VÉRIFICATION : ajoutés par l'IVVQ, ils ne sont produits par aucune
# tâche du plan. Leur effectif entre donc dans le point de départ, jamais dans les
# deltas. En ajouter un sans l'inscrire ici fausserait à nouveau les cumuls — d'où
# la liste explicite, dont le contenu est compté à l'exécution et non écrit à la main.
const VERIFICATION_TEST_FILES := [
    "res://tests/test_presentation_plan4_contract.gd",
    "res://tests/test_lobby_scene.gd",
    "res://tests/test_planning_screen.gd",
    "res://tests/test_execution_screen.gd",
    "res://tests/test_judgment_screen.gd",
    "res://tests/test_end_to_end_match.gd",
    "res://tests/test_food_wars_024_verification.gd",
]

var _db: ContentDB
var _spec: String = ""
var _plan: String = ""

func before_all():
    _db = MatchContent.db()
    _spec = _read(SPEC_PATH)
    _plan = _read(PLAN_PATH)

func _read(path: String) -> String:
    if not FileAccess.file_exists(path):
        return ""
    return FileAccess.get_file_as_string(path)

func _gd_files(root: String) -> PackedStringArray:
    var out := PackedStringArray()
    var stack: Array = [root]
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

# --- Critère 1 : la spec de design existe et couvre les trois sujets exigés ---

func test_critere1_la_spec_de_design_existe():
    assert_true(FileAccess.file_exists(SPEC_PATH), "la spec de design doit exister : %s" % SPEC_PATH)
    assert_gt(_spec.length(), 4000, "la spec doit être un vrai document, pas un squelette")

func test_critere1_la_spec_decrit_l_arbre_de_scenes():
    assert_true(_spec.contains("Arbre de scènes"), "la spec doit contenir une section d'arbre de scènes")
    for node in ["presentation/", "match_session.gd", "lobby.tscn", "match.tscn", "view_models/"]:
        assert_true(_spec.contains(node), "l'arbre de scènes doit nommer %s" % node)
    assert_true(_spec.contains("run/main_scene"), "la spec doit dire quelle scène démarre le jeu")

func test_critere1_la_spec_decrit_le_flux_view_model_vers_ui():
    assert_true(_spec.contains("MatchSession.view()"), "le canal descendant doit être nommé")
    assert_true(_spec.contains("presenter"), "les presenters doivent porter la traduction vue → UI")
    assert_true(_spec.contains("Reconciler"), "la spec doit dire d'où vient le view-model côté invité")
    assert_true(_spec.contains("host_view()"), "la spec doit dire d'où vient le view-model côté hôte")

func test_critere1_la_spec_decrit_le_flux_ui_vers_intentions():
    assert_true(_spec.contains("MatchSession.submit(intent)"), "le canal montant doit être nommé")
    assert_true(_spec.contains("Intention"), "la spec doit parler d'Intentions")
    assert_true(_spec.contains("host_apply_local()"), "la spec doit lever l'asymétrie hôte")
    assert_true(_spec.contains("send_intent()"), "la spec doit lever l'asymétrie invité")

# --- Critère 2 : la décision autoload vs pilotage manuel est prise et justifiée ---

func test_critere2_la_decision_autoload_est_tranchee():
    assert_true(_spec.contains("autoload"), "la spec doit trancher la question de l'autoload")
    assert_true(_spec.contains("MatchSession"), "l'autoload retenu doit être nommé")
    assert_true(_spec.contains("survit au changement de scène"),
        "la décision doit être justifiée (survie au changement de scène)")
    assert_true(_spec.contains("seule boucle de frame"),
        "la décision doit être justifiée (propriété de la boucle de frame)")

func test_critere2_la_decision_survit_a_la_testabilite_headless():
    # Un autoload Node ne doit pas rendre la logique intestable : la spec doit dire
    # comment on le teste sans arbre de scène, sinon la décision est incomplète.
    assert_true(_spec.contains("headless"), "la spec doit dire comment l'autoload reste testable")
    assert_true(_spec.contains("class_name"),
        "la spec doit signaler le conflit class_name / nom d'autoload")

# --- Critère 3 : plan d'implémentation task-par-task ---

func test_critere3_le_plan_existe():
    assert_true(FileAccess.file_exists(PLAN_PATH), "le plan doit exister : %s" % PLAN_PATH)
    assert_gt(_plan.length(), 10000, "le plan doit être un vrai plan d'implémentation")

func test_critere3_le_plan_est_decoupe_en_taches_avec_des_etapes():
    var tasks: Array = []
    var steps_in_current := 0
    var counted_steps: Array = []
    for line in _plan.split("\n"):
        if line.begins_with("## Task "):
            if not tasks.is_empty():
                counted_steps.append(steps_in_current)
            tasks.append(line)
            steps_in_current = 0
        elif line.begins_with("- [ ] **Step"):
            steps_in_current += 1
    counted_steps.append(steps_in_current)
    assert_eq(tasks.size(), 9, "le plan annonce 9 tâches")
    for i in range(counted_steps.size()):
        assert_gt(int(counted_steps[i]), 0, "la tâche %d doit avoir des étapes" % (i + 1))

func test_critere3_le_plan_est_rattache_aux_tickets_021_a_024():
    for ticket in ["food-wars-021", "food-wars-022", "food-wars-023", "food-wars-024"]:
        assert_true(_plan.contains(ticket), "le plan doit rattacher ses tâches à %s" % ticket)
    assert_true(_plan.contains(SPEC_PATH.replace("res://", "")),
        "le plan doit référencer la spec de design")

func test_critere3_chaque_tache_annonce_ses_fichiers():
    var task_count := 0
    var files_count := 0
    for line in _plan.split("\n"):
        if line.begins_with("## Task "):
            task_count += 1
        elif line.begins_with("**Files:**"):
            files_count += 1
    assert_eq(files_count, task_count, "chaque tâche doit annoncer les fichiers qu'elle touche")

# --- Critère 4 : core/ reste pur ---

func test_critere4_core_ne_contient_ni_node_ni_get_tree_ni_scene():
    var offenders := PackedStringArray()
    var files := _gd_files("res://core")
    assert_gt(files.size(), 0, "le scan de core/ doit trouver des fichiers")
    for path in files:
        var src := FileAccess.get_file_as_string(path)
        if src.contains("extends Node") or src.contains("get_tree") or src.contains(".tscn"):
            offenders.append(path)
    assert_eq(offenders.size(), 0,
        "core/ doit rester pur, fichiers fautifs : %s" % str(offenders))

func test_critere4_le_plan_fait_de_la_purete_de_core_un_critere_verifie():
    assert_true(_plan.contains("extends Node\\|get_tree\\|\\.tscn"),
        "le plan doit inscrire le grep de pureté de core/ comme critère")
    assert_true(_plan.contains("presentation/match_session.gd"),
        "le plan doit nommer le seul fichier autorisé à franchir la frontière")

# --- Contrat du plan sur le code déjà livré ---

func test_le_plan_appelle_net_session_avec_les_signatures_reelles():
    var state := GameCore.start_match(_db, _db.match_config, 7, ["p0", "p1"])
    var pair := InMemoryTransport.pair("p0", "p1")
    assert_eq(pair.size(), 2, "InMemoryTransport.pair rend deux transports appairés")
    var host := NetSession.create_host(_db, state, pair[0], "p0", ["p1"])
    var guest := NetSession.create_guest(_db, pair[1], "p1", "p0")

    host.host_apply_local({"type": Intents.ADD_INGREDIENT, "ingredient_id": "tomate"})
    assert_eq(host.host_view()["you"]["ingredients"], ["tomate"], "host_apply_local + host_view")
    assert_eq(int(host.host_state().phase), GameState.Phase.PLANNING, "host_state rend le GameState")

    host.host_tick(1.0)
    assert_lt(float(host.host_state().phase_time_left), 150.0, "host_tick(delta) fait avancer le temps")

    assert_not_null(guest.reconciler, "l'invité expose son reconciler")
    guest.send_intent({"type": Intents.ADD_ACTION, "action_id": "cuire"})
    assert_eq(host.host_state().players["p1"].timeline, ["cuire"], "send_intent traverse le transport")
    assert_true(guest.reconciler.current_view().has("phase"), "reconciler.current_view() rend un view-model")

func test_le_transport_expose_poll_comme_l_appelle_la_boucle_de_frame():
    var pair := InMemoryTransport.pair("p0", "p1")
    var t: ITransport = pair[0]
    t.poll(0.016)   # ne doit pas planter : la boucle de frame du plan sonde le transport
    assert_true(true, "ITransport.poll(delta) existe")

# Ce test affirmait à l'origine que le nom `events_produced` était LIBRE — c'était
# sa raison d'être avant que le plan ne soit déroulé. La tâche T2 vient de l'occuper,
# rendant cette assertion caduque par construction. On l'inverse plutôt que de la
# supprimer : ce qu'il faut désormais figer, c'est que le signal existe ET que rien
# d'existant n'a été écrasé au passage. C'est la seconde moitié — les signaux et la
# propriété préexistants toujours là — qui porte la vérification d'additivité.
func test_events_produced_existe_et_reste_un_ajout_additif():
    var script: Script = load("res://net/net_session.gd")
    assert_not_null(script, "net/net_session.gd doit exister")
    var taken: Array = []
    for s in script.get_script_signal_list():
        taken.append(String(s["name"]))
    for m in script.get_script_method_list():
        taken.append(String(m["name"]))
    for p in script.get_script_property_list():
        taken.append(String(p["name"]))
    assert_true(taken.has("events_produced"),
        "T2 du plan 4 ajoute events_produced à NetSession")
    for existing in ["session_paused", "session_resumed", "session_aborted"]:
        assert_true(taken.has(existing),
            "le plan relaie %s : le signal doit exister" % existing)
    assert_true(taken.has("last_events"), "le plan promet de conserver last_events")

func test_le_plan_appelle_game_core_avec_les_signatures_reelles():
    var state := GameCore.start_match(_db, _db.match_config, 42, ["p0", "p1"])
    var view := GameCore.get_view(_db, state, "p0")
    for key in ["phase", "phase_time_left", "result", "you", "opponents"]:
        assert_true(view.has(key), "get_view doit rendre '%s'" % key)
    var opponent: Dictionary = view["opponents"]["p1"]
    assert_false(opponent.has("hand"), "la main adverse ne doit jamais sortir de get_view")
    assert_true(opponent.has("hand_count"), "le plan lit hand_count chez l'adversaire")
    for key in ["budget_left", "ingredients", "timeline", "hand", "ready", "exec_index", "dish"]:
        assert_true((view["you"] as Dictionary).has(key), "le plan lit you.%s" % key)

func test_les_constantes_utilisees_par_le_plan_existent():
    assert_eq(Intents.ADD_INGREDIENT, "add_ingredient")
    assert_eq(Intents.REMOVE_INGREDIENT, "remove_ingredient")
    assert_eq(Intents.ADD_ACTION, "add_action")
    assert_eq(Intents.REMOVE_ACTION, "remove_action")
    assert_eq(Intents.SET_READY, "set_ready")
    assert_eq(Intents.PLAY_CARD, "play_card")
    assert_eq(GameState.Phase.FINISHED, 3, "le plan boucle jusqu'à Phase.FINISHED")
    assert_eq(Stats.KEYS.size(), 6, "dish_rows promet une ligne par stat")

func test_les_bornes_lues_par_les_presenters_sont_dans_match_config():
    var config: MatchConfigRes = _db.match_config
    assert_not_null(config, "db.match_config doit exister")
    assert_eq(config.ingredients_per_player_max, 6, "MatchConfigRes.ingredients_per_player_max")
    assert_eq(config.timeline_actions_max, 6, "MatchConfigRes.timeline_actions_max")

func test_les_resources_de_contenu_exposent_display_name_et_pas_name():
    var ing: IngredientRes = _db.ingredients["boeuf"]
    var act: ActionRes = _db.actions["cuire"]
    var card: CardRes = _db.cards["card_boost_umami"]
    assert_eq(ing.display_name, "Bœuf")
    assert_eq(act.display_name, "Cuire")
    assert_eq(card.display_name, "Umami+")
    assert_null(ing.get("name"), "les Resources n'ont pas de champ 'name' : le plan a raison d'imposer display_name")

func test_la_regle_de_jouabilite_dupliquee_par_le_plan_existe_bien_dans_le_coeur():
    var state := GameCore.start_match(_db, _db.match_config, 5, ["p0", "p1"])
    var card: CardRes = _db.cards["card_saboter"]
    assert_eq(card.type, CardRes.Type.CONTEXTUAL)
    assert_eq(card.target, CardRes.Target.OPPONENT)
    assert_eq(card.linked_action, "cuire")
    var verdict := CardResolver.is_playable(state, "p0", card)
    assert_false(bool(verdict["ok"]), "carte contextuelle injouable en planning")
    assert_ne(String(verdict["error"]), "", "le cœur fournit un motif que le presenter devra reproduire")

func test_le_contenu_de_production_lu_par_game_content_est_generable():
    if not FileAccess.file_exists(COMPILED_CONTENT_PATH):
        pending("content.json non généré (dossier gitignoré) — lancer python scripts/build_content.py")
        return
    var res := ContentLoader.load_from_json_file(COMPILED_CONTENT_PATH)
    assert_true(res.ok, "GameContent.load_db lira ce fichier ; erreurs : %s" % str(res.errors))
    assert_not_null(res.db.match_config, "le contenu compilé porte un match_config")

# =============================================================================
# Revérification (2026-08-02) — garde-fous des deux blocages levés en revue.
#
# La revue avait bloqué le ticket sur deux points, corrigés depuis dans les deux
# documents. Les sections ci-dessous les figent : sans elles, la correction est
# une phrase dans un document, que rien n'empêche de repartir à la dérive.
# =============================================================================

# --- Blocage 1 : plus aucun .tscn fantôme dans l'un ou l'autre document ---

const ALLOWED_SCENES := ["lobby.tscn", "match.tscn"]
const PHANTOM_SCENES := ["planning.tscn", "execution.tscn", "judgment.tscn"]

func _scene_names(text: String) -> Array:
    var re := RegEx.new()
    re.compile("([A-Za-z_][A-Za-z0-9_]*)\\.tscn")
    var out: Array = []
    for m in re.search_all(text):
        var name: String = m.get_string(1) + ".tscn"
        if not out.has(name):
            out.append(name)
    return out

func test_blocage1_les_deux_documents_ne_nomment_que_lobby_et_match_tscn():
    # §5 de la spec tranche : « seuls deux .tscn existent ». Tout autre nom de
    # scène apparaissant dans la spec ou le plan est une contradiction — c'est
    # exactement ce qui avait bloqué la revue (§10 assignait trois .tscn de plus).
    for doc in [["spec", _spec], ["plan", _plan]]:
        for name in _scene_names(String(doc[1])):
            assert_true(ALLOWED_SCENES.has(name) or PHANTOM_SCENES.has(name),
                "%s : nom de scène inattendu %s" % [doc[0], name])

func test_blocage1_les_scenes_fantomes_ne_sont_citees_que_pour_etre_niees():
    # `planning.tscn` & co. n'ont le droit d'apparaître que dans la phrase qui
    # affirme leur INEXISTENCE. Si l'une d'elles réapparaît dans une table de
    # découpage, aucune négation ne la précède et ce test tombe.
    for doc in [["spec", _spec], ["plan", _plan]]:
        var text: String = String(doc[1])
        for phantom in PHANTOM_SCENES:
            var from := 0
            while true:
                var at := text.find(phantom, from)
                if at < 0:
                    break
                var window: String = text.substr(maxi(0, at - 220), mini(220, at))
                var denied := window.contains("n'existe") or window.to_lower().contains("aucun") \
                    or window.contains("ni `")
                assert_true(denied,
                    "%s : %s est cité comme s'il existait — contexte : « ...%s »"
                        % [doc[0], phantom, window.substr(maxi(0, window.length() - 90))])
                from = at + phantom.length()

func test_blocage1_la_spec_affirme_explicitement_l_absence_des_trois_scenes():
    assert_true(_spec.contains("Aucun `.tscn` au-delà des deux de 021"),
        "§10 doit affirmer qu'aucune autre scène n'est créée")
    assert_true(_spec.contains("Seuls deux `.tscn` existent"),
        "§5 doit rester la règle de référence")
    var table_022 := ""
    var table_023 := ""
    for line in _spec.split("\n"):
        if line.contains("**food-wars-022**"):
            table_022 = line
        elif line.contains("**food-wars-023**"):
            table_023 = line
    assert_false(table_022.contains(".tscn"), "la ligne 022 de §10 ne doit assigner aucun .tscn")
    assert_false(table_023.contains(".tscn"), "la ligne 023 de §10 ne doit assigner aucun .tscn")

# --- Blocage 2 : les cinq critères de 022/023 sont vraiment planifiés ---

func _task_section(n: int) -> String:
    var start := _plan.find("## Task %d " % n)
    if start < 0:
        return ""
    var end := _plan.find("## Task %d " % (n + 1), start)
    if end < 0:
        end = _plan.find("## Récapitulatif des tests", start)
    if end < 0:
        end = _plan.length()
    return _plan.substr(start, end - start)

func test_blocage2_les_sections_de_taches_sont_decoupables():
    for n in range(1, 10):
        assert_gt(_task_section(n).length(), 200, "la tâche T%d doit être isolable" % n)

func test_blocage2_022_intention_refusee_a_un_retour_visuel_en_t6():
    # La revue l'avait trouvé en T9 (ticket 024) alors que le critère appartient
    # à 022. Il doit vivre dans l'écran de planning, et nulle part ailleurs.
    var t6 := _task_section(6)
    assert_true(t6.contains("intent_rejected"),
        "T6 doit capter l'événement de rejet du cœur")
    assert_true(t6.contains("food-wars-022"),
        "T6 doit se réclamer du critère de 022")
    assert_true(t6.contains("events_received"),
        "un rejet est ponctuel : il se capte par signal, pas dans refresh()")
    assert_false(_task_section(9).contains("intent_rejected"),
        "le rejet d'Intention n'est plus dans T9 : ce n'est pas une panne réseau")

func test_blocage2_023_evenements_aleatoires_annonces_t7_puis_t8():
    var t7 := _task_section(7)
    var t8 := _task_section(8)
    assert_true(t7.contains("static func event_lines(events: Array)"),
        "T7 doit implémenter ExecutionPresenter.event_lines, pas seulement la citer")
    assert_true(t7.contains("event_fired"), "T7 doit filtrer sur le type réel du cœur")
    assert_true(t8.contains("ExecutionPresenter.event_lines"),
        "T8 doit afficher les lignes d'événements à l'écran d'exécution")

func test_blocage2_023_les_deux_plats_reveles_t7_puis_t8():
    var t7 := _task_section(7)
    assert_true(t7.contains("static func dish_comparison(view: Dictionary)"),
        "T7 doit implémenter JudgmentPresenter.dish_comparison")
    assert_true(_task_section(8).contains("JudgmentPresenter.dish_comparison"),
        "T8 doit afficher la comparaison des deux plats")

func test_blocage2_023_detail_du_score_par_critere_t7_puis_t8():
    var t7 := _task_section(7)
    assert_true(t7.contains("static func score_breakdown(db: ContentDB, view: Dictionary)"),
        "T7 doit implémenter JudgmentPresenter.score_breakdown")
    assert_true(t7.contains("db.criteria"), "le détail se dérive du contenu, pas de core/")
    assert_true(_task_section(8).contains("JudgmentPresenter.score_breakdown"),
        "T8 doit afficher le détail par critère")

func test_blocage2_023_retour_au_menu_depuis_l_ecran_de_fin_en_t8():
    var t8 := _task_section(8)
    assert_true(t8.contains("Retour au menu"), "T8 doit poser le bouton de fin de partie")
    assert_true(t8.contains("JudgmentScreen"), "il vit sur l'écran de jugement")
    assert_true(t8.contains("change_scene_to_file"), "il ramène bien au lobby")

func test_blocage2_la_coquille_n_ecoute_plus_les_evenements_de_jeu():
    # Partage explicite : le bandeau de la coquille ne porte que l'état du LIEN
    # réseau. Une règle de jeu refusée n'a pas à clignoter dans un bandeau de panne.
    var t9 := _task_section(9)
    assert_true(t9.contains("**Pas** `events_received`") or t9.contains("n'écoute **pas** `events_received`"),
        "T9 doit dire explicitement que la coquille n'écoute pas events_received")

# --- Le nouveau code du plan est-il cohérent avec le cœur réellement livré ? ---

func _judged_view() -> Dictionary:
    # Deux plats non nuls et différents : sur des plats à zéro, toute somme de
    # détail par critère serait juste par accident.
    var state := GameCore.start_match(_db, _db.match_config, 13, ["p0", "p1"])
    state.players["p0"].ingredients = ["boeuf", "tomate"]
    state.players["p1"].ingredients = ["sucre"]
    state.phase = GameState.Phase.JUDGMENT
    return GameCore.get_view(_db, state, "p0")

func test_score_breakdown_tel_qu_ecrit_somme_bien_au_score_du_coeur():
    # Réplique exacte de l'algorithme écrit en T7. S'il ne redonnait pas
    # JudgmentEngine.score_dish, le « détail du score » mentirait au joueur.
    var view := _judged_view()
    var mine: Dictionary = (view["you"] as Dictionary)["dish"]
    var ids: Array = _db.criteria.keys()
    ids.sort()
    assert_gt(ids.size(), 0, "le contenu définit au moins un critère")
    var total := 0.0
    for cid in ids:
        var c: CriterionRes = _db.criteria[cid]
        assert_eq(c.id, String(cid), "db.criteria est indexé par l'id du critère")
        total += float(int(mine.get(c.id, 0))) * c.weight
    assert_gt(total, 0.0, "plat non nul : sinon l'égalité serait triviale")
    assert_almost_eq(total, JudgmentEngine.score_dish(mine, _db.criteria.values()), 0.001,
        "le détail par critère doit sommer au score du cœur")

func test_event_lines_filtre_la_forme_reellement_produite_par_event_scheduler():
    var state := GameCore.start_match(_db, _db.match_config, 3, ["p0", "p1"])
    state.phase = GameState.Phase.EXECUTION
    state.event_timer_left = 0.1
    var events := EventScheduler.tick(_db, state, 1.0)
    assert_gt(events.size(), 0, "le contenu doit pouvoir déclencher un événement en exécution")
    var fired: Dictionary = events[0]
    assert_eq(String(fired["type"]), "event_fired",
        "event_lines filtre sur ce type exact")
    assert_true(fired.has("event_id"), "event_lines retombe sur event_id")
    assert_true(fired.has("description"),
        "event_lines affiche description : le display_name lisible de l'événement")
    assert_ne(String(fired["description"]), "", "la description n'est pas vide")

func test_dish_comparison_peut_lire_les_deux_plats_dans_la_vue():
    var view := _judged_view()
    var mine: Dictionary = (view["you"] as Dictionary)["dish"]
    var opponents: Dictionary = view["opponents"]
    var theirs: Dictionary = (opponents["p1"] as Dictionary)["dish"]
    assert_eq(int(mine.get("umami", 0)), 8, "bœuf 5 + tomate 3")
    assert_eq(int(theirs.get("sucre", 0)), 6, "le plat adverse est bien exposé par _public_view")
    assert_ne(mine, theirs, "les deux plats doivent être distincts pour que la révélation ait du sens")
    for k in Stats.KEYS:
        assert_true(mine.has(k) and theirs.has(k),
            "dish_comparison boucle sur Stats.KEYS : la stat '%s' doit exister des deux côtés" % k)

func test_view_signature_a_raison_de_muter_stat_modifiers_plutot_que_dish():
    # Le test ajouté en T5 mute `stat_modifiers`. C'est correct parce que
    # PlayerState ne STOCKE pas de plat : Dish.compute le dérive.
    var p := PlayerState.new()
    assert_null(p.get("dish"), "PlayerState n'a pas de champ 'dish' : il est dérivé")
    assert_true(p.get("stat_modifiers") is Dictionary,
        "stat_modifiers est le champ que touchent cartes et événements")
    var state := GameCore.start_match(_db, _db.match_config, 99, ["p0", "p1"])
    var before: Dictionary = (GameCore.get_view(_db, state, "p0")["you"] as Dictionary)["dish"]
    var you: PlayerState = state.players["p0"]
    you.stat_modifiers[Stats.KEYS[0]] = int(you.stat_modifiers.get(Stats.KEYS[0], 0)) + 5
    var after: Dictionary = (GameCore.get_view(_db, state, "p0")["you"] as Dictionary)["dish"]
    assert_ne(before, after, "muter stat_modifiers change bien le plat rendu par la vue")
    assert_eq(int(after[Stats.KEYS[0]]) - int(before[Stats.KEYS[0]]), 5,
        "et l'écart n'est pas rogné par le clamp de Dish.compute")

func test_la_signature_de_vue_du_plan_couvre_dish_et_hand_count():
    var t5 := _task_section(5)
    assert_true(t5.contains("you.get(\"dish\", {})"), "ViewSignature doit intégrer le plat local")
    assert_true(t5.contains("o.get(\"dish\", {})"), "…et celui de l'adversaire")
    assert_true(t5.contains("o.get(\"hand_count\", 0)"),
        "…ainsi que hand_count, seule info de main que _public_view laisse passer")

# --- Le récapitulatif des tests est-il d'accord avec les tâches ? ---

func _declared_tests_for(marker: String) -> int:
    var at := _plan.find(marker)
    if at < 0:
        return -1
    var end := _plan.find("- [ ] **Step", at)
    var next_file := _plan.find("Créer `tests/", at + marker.length())
    if next_file >= 0 and (end < 0 or next_file < end):
        end = next_file
    if end < 0:
        end = _plan.length()
    var body := _plan.substr(at, end - at)
    return body.split("func test_").size() - 1

func _recap_counts() -> Dictionary:
    var out: Dictionary = {}
    var re := RegEx.new()
    re.compile("\\|\\s*`(tests/[a-z_]+\\.gd)`[^|]*\\|\\s*\\+?(\\d+)\\s*\\|")
    for m in re.search_all(_plan):
        out[m.get_string(1)] = int(m.get_string(2))
    return out

func test_le_recapitulatif_compte_les_tests_reellement_ecrits_dans_les_taches():
    var recap := _recap_counts()
    assert_eq(recap.size(), 8, "le récapitulatif liste huit fichiers de test")
    var markers := {
        "tests/test_game_content.gd": "Créer `tests/test_game_content.gd`",
        "tests/test_net_session.gd": "Ajouter à la fin de `tests/test_net_session.gd`",
        "tests/test_match_session.gd": "Créer `tests/test_match_session.gd`",
        "tests/test_view_signature.gd": "Créer `tests/test_view_signature.gd`",
        "tests/test_planning_presenter.gd": "Créer `tests/test_planning_presenter.gd`",
        "tests/test_card_playability_equivalence.gd": "Créer `tests/test_card_playability_equivalence.gd`",
        "tests/test_execution_presenter.gd": "Créer `tests/test_execution_presenter.gd`",
        "tests/test_judgment_presenter.gd": "Créer `tests/test_judgment_presenter.gd`",
    }
    for file in markers.keys():
        assert_true(recap.has(file), "le récapitulatif doit citer %s" % file)
        var written := _declared_tests_for(String(markers[file]))
        assert_eq(written, int(recap.get(file, -1)),
            "%s : %d tests écrits dans la tâche vs %d annoncés au récapitulatif"
                % [file, written, recap.get(file, -1)])

func test_les_deltas_par_tache_somment_aux_cumuls_annonces():
    var re_delta := RegEx.new()
    re_delta.compile("T(\\d) \\+(\\d+)")
    var deltas: Array = []
    for m in re_delta.search_all(_plan.substr(_plan.find("répartis par tâche"))):
        deltas.append(int(m.get_string(2)))
    assert_eq(deltas.size(), 9, "un delta par tâche")

    var re_total := RegEx.new()
    re_total.compile("Soit \\*\\*(\\d+) tests neufs\\*\\*")
    var claimed_new := int(re_total.search(_plan).get_string(1))
    var sum_deltas := 0
    for d in deltas:
        sum_deltas += int(d)
    assert_eq(sum_deltas, claimed_new, "les deltas doivent sommer au nombre de tests neufs annoncé")

    var recap_sum := 0
    for v in _recap_counts().values():
        recap_sum += int(v)
    assert_eq(recap_sum, claimed_new, "le récapitulatif doit sommer au même nombre")

    var re_cumul := RegEx.new()
    re_cumul.compile("\\d+")
    var tail := _plan.substr(_plan.find("Cumuls attendus"), 220)
    var cumuls: Array = []
    for m in re_cumul.search_all(tail):
        cumuls.append(int(m.get_string(0)))
    assert_gt(cumuls.size(), 8, "neuf cumuls attendus")
    # Le point de départ n'est PAS codé en dur : l'écrire à la main condamne le garde
    # à répéter l'erreur du document dès qu'on ajoute un test de vérification. C'est
    # arrivé deux fois — la valeur 150 restée en place quand ce fichier est passé de
    # 21 à 38 tests, puis les cumuls périmés de 16 quand la vérification de
    # food-wars-021 a ajouté un SECOND fichier, que le garde ne comptait pas.
    # On le dérive donc de tous les fichiers de vérification, pas du seul courant.
    var base := REFERENCE_TESTS + _verification_test_count()
    # Pas `assert_string_contains` : son 3e paramètre est `match_case`, pas un
    # message — la phrase explicative y était avalée en silence.
    assert_true(_plan.contains("Le point de départ est %d" % base),
        "le plan doit annoncer le même point de départ que celui qu'on mesure (%d)" % base)
    var running := base
    for i in range(9):
        running += int(deltas[i])
        assert_eq(int(cumuls[i]), running,
            "cumul annoncé après T%d incohérent avec les deltas" % (i + 1))
    assert_eq(running, base + claimed_new, "le total de fin de plan doit boucler")

# --- Le même garde, étendu aux chiffres que personne ne gardait ---
#
# Troisième fois que ce document dérive sur ses propres totaux. Les deux premières
# sont racontées plus haut ; la troisième a été trouvée en revue de food-wars-024 :
# le récapitulatif était juste, mais les neuf lignes « Expected : … N tests » des
# tâches annonçaient encore le total d'avant, et T9 — la tâche du ticket en cours —
# envoyait son exécutant vérifier 305 là où la suite en rend 325. Le garde ne lisait
# que `Le point de départ est` et les cumuls, donc il n'a rien vu.
#
# Le principe est le même qu'ailleurs ici : aucun chiffre écrit à la main dans le
# document n'est cru sur parole, tous sont recalculés à l'exécution.

func _cumuls() -> Array:
    var re := RegEx.new()
    re.compile("\\d+")
    var out: Array = []
    for m in re.search_all(_plan.substr(_plan.find("Cumuls attendus"), 220)):
        out.append(int(m.get_string(0)))
    return out

func test_chaque_tache_annonce_le_meme_total_que_les_cumuls():
    # Une tâche dit « lance la suite, attends-toi à N » ; le récapitulatif dit
    # « après cette tâche, il y en a M ». N et M sont le même nombre.
    var cumuls := _cumuls()
    assert_gt(cumuls.size(), 8, "neuf cumuls doivent être lisibles")
    var re := RegEx.new()
    re.compile("Expected : « All tests passed! », (\\d+) tests")
    for n in range(1, 10):
        var section := _task_section(n)
        var m := re.search(section)
        assert_not_null(m, "T%d doit annoncer le total attendu après sa propre étape de suite" % n)
        if m == null:
            continue
        assert_eq(int(m.get_string(1)), int(cumuls[n - 1]),
            "T%d annonce %s tests alors que le cumul après T%d vaut %d"
                % [n, m.get_string(1), n, int(cumuls[n - 1])])

func test_le_point_de_depart_est_annonce_du_meme_chiffre_partout():
    # Le point de départ est écrit TROIS fois : dans les contraintes d'entrée, en
    # clair au récapitulatif, puis dans le paragraphe qui décrit ce garde-ci. Les
    # trois doivent suivre la mesure.
    #
    # La première version de ce test n'en couvrait que deux et s'appelait pourtant
    # déjà « partout » — la vérification de 024 a trouvé le troisième site resté à
    # 184 pendant que les deux autres passaient à 273, c'est-à-dire exactement la
    # dérive que ce test prétendait clore. `git show 7f2a9c5` montre que les trois
    # étaient maintenus ensemble au réalignement précédent.
    var base := REFERENCE_TESTS + _verification_test_count()
    # `assert_string_contains` prend (text, search, match_case) : son 3e paramètre
    # n'est PAS un message. Y passer une phrase la perd et force match_case à une
    # valeur fortuite — d'où `assert_true`, qui accepte un vrai message.
    assert_true(_plan.contains("Le point de départ est %d" % base),
        "le récapitulatif doit annoncer le point de départ mesuré (%d)" % base)
    assert_true(_plan.contains("Le chiffre %d est lui-même sous garde" % base),
        "le paragraphe du garde doit citer le même point de départ que la mesure (%d)" % base)
    assert_true(_plan.contains("les %d tests Godot existants restent verts" % base),
        "les contraintes d'entrée du plan doivent citer le même point de départ (%d)" % base)

# Compte les tests de TOUS les fichiers de vérification, à l'exécution, en lisant
# leur source. On ne passe pas par get_method_list() : il ne voit que le script
# courant, et c'est exactement l'angle mort qui a laissé les cumuls dériver de 16
# quand la vérification de food-wars-021 a ajouté un second fichier.
func _verification_test_count() -> int:
    var n := 0
    for path in VERIFICATION_TEST_FILES:
        assert_true(FileAccess.file_exists(path),
            "fichier de vérification déclaré mais absent : %s" % path)
        var src := FileAccess.get_file_as_string(path)
        for line in src.split("\n"):
            if String(line).begins_with("func test_"):
                n += 1
    return n

# --- Blocage 2 de la revue n°2 : un critère planifié mais jamais vérifié ---
#
# Les presenters sont couverts sous GUT, mais la moitié « écran » d'un critère ne
# l'est pas : un presenter juste dont personne n'affiche le résultat laisse le
# critère non satisfait, suite verte et cases cochées. Chacun des cinq éléments
# d'interface doit donc apparaître DEUX fois dans le plan : à l'endroit qui le
# crée, et dans une checklist de vérification manuelle.

const UI_ELEMENTS := {
    "Action refusée": "food-wars-022 — retour visuel sur Intention refusée",
    "Événements": "food-wars-023 — événements aléatoires annoncés",
    "Les deux plats": "food-wars-023 — les deux plats révélés",
    "Détail du score": "food-wars-023 — détail du score par critère",
    "Retour au menu": "food-wars-023 — retour au menu depuis l'écran de fin",
}

func _manual_checklists() -> String:
    # Les blocs de vérification manuelle : « Vérification manuelle » dans les tâches,
    # et les sections de docs/MANUAL-E2E.md recopiées par T9.
    var out := ""
    var lines := _plan.split("\n")
    var inside := false
    for line in lines:
        var l := String(line)
        if l.begins_with("- [ ] **Step") :
            inside = l.contains("Vérification manuelle") or l.contains("checklist")
        elif l.begins_with("### ") and (l.contains("Partie locale") or l.contains("Partie en réseau")):
            inside = true
        elif l.begins_with("## "):
            inside = false
        if inside:
            out += l + "\n"
    return out

func test_chaque_element_d_interface_a_une_etape_de_verification():
    var checklists := _manual_checklists()
    assert_gt(checklists.length(), 500, "les checklists manuelles doivent être trouvées")
    for element in UI_ELEMENTS:
        assert_true(_plan.contains(element),
            "le plan doit créer l'élément « %s » (%s)" % [element, UI_ELEMENTS[element]])
        assert_true(checklists.contains(element),
            "« %s » n'est vérifié nulle part : %s" % [element, UI_ELEMENTS[element]])
