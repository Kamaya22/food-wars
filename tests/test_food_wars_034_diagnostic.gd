extends GutTest

# Régression du ticket food-wars-034 : « Contenu présent mais inutilisable :
# diagnostic trompeur ».
#
# Deux défauts de TEXTE (le refus de partie et les boutons grisés de 025 ne
# changent pas) :
#   * un fichier présent mais illisible (chmod 000) était rapporté comme
#     « JSON invalide », avec le conseil de relancer build_content.py, qui ne
#     répare pas des droits ;
#   * le lobby préfixait toujours « Contenu introuvable : », même pour un fichier
#     trouvé mais corrompu ou invalide.
#
# La distinction voyage en donnée structurée (ContentLoader.Failure sur le
# LoadResult, MatchSession.content_missing()), jamais en analysant un message.
#
# Chaque cas fige à la fois content_problem() et le label du lobby. Les fichiers
# sont écrits sous user:// et effacés en after_all. Le lobby lit le VRAI
# singleton : son état de boot (db et diagnostic) est sauvegardé puis rendu.

const LOBBY_SCENE := "res://presentation/scenes/lobby.tscn"
const EDGE_DIR := "user://food_wars_034_diagnostic"
const BUILD_HINT := "python scripts/build_content.py"
const PERMISSIONS_HINT := "droits de lecture"
const MISSING_PREFIX := "Contenu introuvable : "
const UNUSABLE_PREFIX := "Contenu injouable : "

var _saved := {}

func before_all():
    _saved = {
        "db": MatchSession._db,
        "loaded_db": MatchSession._loaded_db,
        "problem": MatchSession._load_problem,
        "failure": MatchSession._load_failure,
    }
    DirAccess.make_dir_recursive_absolute(EDGE_DIR)

func after_each():
    MatchSession.leave()

func after_all():
    MatchSession._db = _saved["db"]
    MatchSession._loaded_db = _saved["loaded_db"]
    MatchSession._load_problem = _saved["problem"]
    MatchSession._load_failure = _saved["failure"]
    var dir := DirAccess.open(EDGE_DIR)
    if dir != null:
        for f in dir.get_files():
            var p := EDGE_DIR.path_join(f)
            FileAccess.set_unix_permissions(p, 420)
            DirAccess.remove_absolute(p)
        DirAccess.remove_absolute(EDGE_DIR)

# --- utilitaires ---

func _write_edge(name: String, text: String) -> String:
    var path := EDGE_DIR.path_join(name)
    var f := FileAccess.open(path, FileAccess.WRITE)
    f.store_string(text)
    f.close()
    return path

# Charge le fichier dans le singleton (ce que fait _ready() en jeu) et ouvre le
# lobby ; rend [content_problem(), texte du label].
func _boot_and_open_lobby(path: String) -> Array:
    MatchSession.boot_from_file(path)
    assert_push_error("Contenu injouable")
    assert_false(MatchSession.content_ready(), "%s : injouable" % path)
    var problem: String = MatchSession.content_problem()
    var lobby: Control = (load(LOBBY_SCENE) as PackedScene).instantiate()
    add_child_autofree(lobby)
    var label: String = lobby._status.text
    for b in lobby._game_buttons:
        assert_true(b.disabled, "%s : « %s » reste grisé (025)" % [path, b.text])
    return [problem, label]

func _assert_contains(text: String, part: String, what: String) -> void:
    assert_true(text.contains(part), "%s : « %s » attendu, vu : %s" % [what, part, text])

func _assert_not_contains(text: String, part: String, what: String) -> void:
    assert_false(text.contains(part), "%s : « %s » inattendu, vu : %s" % [what, part, text])

# Fichier trouvé mais inutilisable : préfixe neutre, conseil de reconstruction.
func _assert_present_but_invalid(path: String, reason: String) -> void:
    var r := _boot_and_open_lobby(path)
    var problem: String = r[0]
    var label: String = r[1]
    _assert_contains(problem, reason, "content_problem")
    _assert_contains(problem, BUILD_HINT, "content_problem")
    _assert_not_contains(problem, "introuvable", "content_problem")
    assert_true(label.begins_with(UNUSABLE_PREFIX + reason),
        "lobby : « %s%s… » attendu, vu : %s" % [UNUSABLE_PREFIX, reason, label])
    _assert_not_contains(label, "introuvable", "lobby")
    _assert_contains(label, BUILD_HINT, "lobby")

# --- ContentLoader : la nature de l'échec est une donnée ---

func test_le_chargeur_classe_la_nature_de_l_echec():
    var absent := ContentLoader.load_from_json_file(EDGE_DIR.path_join("absent.json"))
    assert_eq(absent.failure, ContentLoader.Failure.MISSING, "fichier absent")
    var corrompu := ContentLoader.load_from_json_file(_write_edge("k_corrompu.json", "{\"a\": "))
    assert_eq(corrompu.failure, ContentLoader.Failure.INVALID, "JSON corrompu")
    var raw := ValidContent.make()
    raw.erase("match_config")
    var sans_mc := ContentLoader.load_from_json_file(_write_edge("k_sans_mc.json", JSON.stringify(raw)))
    assert_eq(sans_mc.failure, ContentLoader.Failure.INVALID, "match_config manquant")
    var ok := ContentLoader.load_from_json_file(_write_edge("k_ok.json", JSON.stringify(ValidContent.make())))
    assert_true(ok.ok, "contenu valide : %s" % str(ok.errors))
    assert_eq(ok.failure, ContentLoader.Failure.NONE, "contenu valide")

# --- Fichier absent : seul cas « introuvable » ---

func test_fichier_absent_reste_introuvable_et_cite_build_content():
    var path := EDGE_DIR.path_join("absent.json")
    var r := _boot_and_open_lobby(path)
    var problem: String = r[0]
    var label: String = r[1]
    _assert_contains(problem, "fichier introuvable : " + path, "content_problem")
    _assert_contains(problem, BUILD_HINT, "content_problem")
    assert_true(MatchSession.content_missing(), "un fichier absent est « manquant »")
    assert_true(label.begins_with(MISSING_PREFIX + "fichier introuvable : " + path),
        "lobby : vu : %s" % label)
    _assert_contains(label, BUILD_HINT, "lobby")

# --- Fichier présent mais illisible ---

func test_fichier_illisible_parle_de_lecture_et_de_droits():
    var path := _write_edge("illisible.json", JSON.stringify(ValidContent.make()))
    FileAccess.set_unix_permissions(path, 0)
    var probe := FileAccess.open(path, FileAccess.READ)
    if probe != null:
        probe.close()
        FileAccess.set_unix_permissions(path, 420)
        pending("le compte courant lit malgré chmod 000 (root ?) : cas non reproductible ici")
        return
    var open_error := error_string(FileAccess.get_open_error())
    var loaded := ContentLoader.load_from_json_file(path)
    assert_eq(loaded.failure, ContentLoader.Failure.UNREADABLE, "fichier illisible")
    var r := _boot_and_open_lobby(path)
    FileAccess.set_unix_permissions(path, 420)
    var problem: String = r[0]
    var label: String = r[1]
    _assert_contains(problem, "lecture impossible : " + path, "content_problem")
    _assert_contains(problem, open_error, "content_problem (erreur d'ouverture)")
    _assert_contains(problem, PERMISSIONS_HINT, "content_problem")
    _assert_not_contains(problem, "JSON", "content_problem")
    _assert_not_contains(problem, BUILD_HINT, "content_problem")
    assert_false(MatchSession.content_missing(), "un fichier illisible a été trouvé")
    assert_true(label.begins_with(UNUSABLE_PREFIX + "lecture impossible : "),
        "lobby : vu : %s" % label)
    _assert_not_contains(label, "introuvable", "lobby")
    _assert_not_contains(label, "JSON", "lobby")
    _assert_contains(label, PERMISSIONS_HINT, "lobby")

# --- Fichier présent, lisible, mais injouable ---

func test_json_corrompu_est_injouable_pas_introuvable():
    _assert_present_but_invalid(_write_edge("corrompu.json", '{"ingredients": [ {"id": "tom'),
        "JSON invalide")

func test_fichier_vide_est_injouable_pas_introuvable():
    _assert_present_but_invalid(_write_edge("vide.json", ""), "JSON invalide")

func test_match_config_manquant_est_injouable_pas_introuvable():
    var raw := ValidContent.make()
    raw.erase("match_config")
    _assert_present_but_invalid(_write_edge("sans_match_config.json", JSON.stringify(raw)),
        "match_config manquant")

func test_validation_en_echec_est_injouable_pas_introuvable():
    var raw := ValidContent.make()
    raw["ingredients"][0]["cost"] = -3
    _assert_present_but_invalid(_write_edge("cout_negatif.json", JSON.stringify(raw)),
        "ingredient '%s' : cost negatif" % raw["ingredients"][0]["id"])
