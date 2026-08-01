class_name GameContent
extends RefCounted

# Chemin de chargement du contenu de PRODUCTION. Les tests utilisent la fixture
# MatchContent ; ceci est ce que charge le jeu au démarrage.
const CONTENT_PATH := "res://content/compiled/content.json"

static func load_db(path: String = CONTENT_PATH) -> ContentDB:
    var res := ContentLoader.load_from_json_file(path)
    if not res.ok:
        push_error("Contenu injouable (%s) : %s — lancer `python scripts/build_content.py`"
            % [path, str(res.errors)])
    return res.db
