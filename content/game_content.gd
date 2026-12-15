class_name GameContent
extends RefCounted

# Chemin de chargement du contenu de PRODUCTION. Les tests utilisent la fixture
# MatchContent ; ceci est ce que charge le jeu au démarrage.
const CONTENT_PATH := "res://content/compiled/content.json"

# Remède proposé selon la nature de l'échec (food-wars-034) : relancer le build
# répare un fichier absent, corrompu ou invalide, pas des droits de lecture.
const BUILD_HINT := "lancer `python scripts/build_content.py`"
const PERMISSIONS_HINT := "vérifier les droits de lecture du fichier"

static func remedy(failure: int) -> String:
    if failure == ContentLoader.Failure.UNREADABLE:
        return PERMISSIONS_HINT
    return BUILD_HINT

# Rend le résultat COMPLET du chargement (ok + erreurs), pour que l'appelant puisse
# porter l'état « injouable » jusqu'à l'écran (food-wars-025). L'échec reste
# bruyant en console : push_error, comme avant.
static func load_result(path: String = CONTENT_PATH) -> ContentLoader.LoadResult:
    var res := ContentLoader.load_from_json_file(path)
    if not res.ok:
        push_error("Contenu injouable (%s) : %s — %s"
            % [path, str(res.errors), remedy(res.failure)])
    return res

static func load_db(path: String = CONTENT_PATH) -> ContentDB:
    return load_result(path).db
