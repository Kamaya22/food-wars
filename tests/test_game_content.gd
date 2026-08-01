extends GutTest

const PATH := "res://content/compiled/content.json"

func test_load_db_charge_le_contenu_compile():
    if not FileAccess.file_exists(PATH):
        pending("content.json non généré — lancer python scripts/build_content.py")
        return
    var db := GameContent.load_db()
    assert_true(db.ingredients.has("tomate"), "l'ingrédient 'tomate' doit être chargé")
    assert_true(db.cards.has("card_saboter"), "la carte 'card_saboter' doit être chargée")
    assert_not_null(db.match_config, "match_config doit être chargé")

func test_load_db_sur_fichier_absent_rend_une_db_vide_sans_planter():
    # Chemin volontairement inexistant : on veut un échec bruyant mais pas un crash.
    var db := GameContent.load_db("res://content/compiled/inexistant.json")
    assert_eq(db.ingredients.size(), 0, "db vide plutôt qu'un plantage")
    # GUT 9.5 fait échouer tout test sur un push_error non déclaré. On l'affirme
    # explicitement : l'échec bruyant EST le comportement attendu, pas un effet de
    # bord toléré — un chargement silencieux laisserait le jeu démarrer sans contenu.
    assert_push_error("Contenu injouable")
