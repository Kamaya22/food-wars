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

func test_events_produced_serait_bien_un_ajout_strictement_nouveau():
    var script: Script = load("res://net/net_session.gd")
    assert_not_null(script, "net/net_session.gd doit exister")
    var taken: Array = []
    for s in script.get_script_signal_list():
        taken.append(String(s["name"]))
    for m in script.get_script_method_list():
        taken.append(String(m["name"]))
    for p in script.get_script_property_list():
        taken.append(String(p["name"]))
    assert_false(taken.has("events_produced"),
        "le plan ajoute events_produced : le nom doit être libre aujourd'hui")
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
