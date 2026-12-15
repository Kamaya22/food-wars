extends GutTest

# Régression du ticket food-wars-028 : « Accès non gardés dans PlanningPresenter :
# un id de contenu inconnu plante l'écran ».
#
# Déclencheur réaliste : la vue vient de l'hôte, la ContentDB est locale, et rien
# n'impose aux deux pairs le même contenu. Un id présent dans la vue mais absent de
# la db locale ne doit jamais planter un écran. GUT 9.5 fait échouer tout test qui
# déclenche une erreur runtime non déclarée : l'absence de plantage est donc
# vérifiée par chacun des tests ci-dessous.
#
# Comportement retenu, selon la façon dont l'écran consomme les lignes :
#   * listes POSITIONNELLES (ingrédients choisis, timeline, progression, timeline
#     adverse) : libellé de repli, jamais de ligne sautée. Les écrans renvoient la
#     position de l'item cliqué dans REMOVE_INGREDIENT / REMOVE_ACTION ; sauter une
#     ligne décalerait toutes les suivantes et ferait retirer le mauvais créneau.
#   * main (hand_rows) : ligne ignorée, comme avant. L'écran renvoie un card_id, pas
#     une position : sauter une carte inconnue ne fait viser aucune autre carte.

const INCONNU_ING := "ingredient_venu_d_ailleurs"
const INCONNU_ACT := "action_venue_d_ailleurs"

var _db: ContentDB

func before_all():
    _db = MatchContent.db()

func _vue(you: Dictionary, opponents: Dictionary = {}) -> Dictionary:
    return {
        "phase": GameState.Phase.PLANNING,
        "phase_time_left": 10.0,
        "result": {},
        "you": you,
        "opponents": opponents,
    }

func test_les_ids_de_test_sont_bien_absents_de_la_db():
    assert_false(_db.ingredients.has(INCONNU_ING))
    assert_false(_db.actions.has(INCONNU_ACT))
    assert_true(_db.ingredients.has("tomate"))
    assert_true(_db.actions.has("cuire"))

# --- PlanningPresenter.chosen_ingredients ---

func test_ingredients_choisis_survivent_a_un_id_inconnu():
    var view := _vue({"ingredients": ["tomate", INCONNU_ING, "citron"]})
    var rows := PlanningPresenter.chosen_ingredients(_db, view)
    assert_eq(rows.size(), 3, "aucune ligne sautée : la position est l'index renvoyé")
    for i in range(rows.size()):
        assert_eq(int(rows[i]["index"]), i, "la ligne %d porte l'index %d" % [i, i])
    assert_eq(String(rows[1]["id"]), INCONNU_ING)
    assert_eq(String(rows[1]["name"]), PlanningPresenter.unknown_label(INCONNU_ING))
    assert_eq(int(rows[1]["cost"]), 0, "coût inconnu affiché à 0")
    assert_false(bool(rows[1]["known"]))
    assert_true(bool(rows[0]["known"]))
    assert_eq(String(rows[2]["id"]), "citron", "la ligne suivante n'est pas décalée")

# --- PlanningPresenter.timeline_rows ---

func test_timeline_survit_a_un_id_inconnu():
    var view := _vue({"timeline": ["cuire", INCONNU_ACT, "cuire"]})
    var rows := PlanningPresenter.timeline_rows(_db, view)
    assert_eq(rows.size(), 3, "aucun créneau sauté : la position est l'index renvoyé")
    for i in range(rows.size()):
        assert_eq(int(rows[i]["index"]), i, "le créneau %d porte l'index %d" % [i, i])
    assert_eq(String(rows[1]["id"]), INCONNU_ACT)
    assert_eq(String(rows[1]["name"]), PlanningPresenter.unknown_label(INCONNU_ACT))
    assert_false(bool(rows[1]["known"]))
    assert_true(bool(rows[2]["known"]))

func test_retirer_le_creneau_apres_l_inconnu_vise_le_bon_index():
    # Ce que fait l'écran : position de l'item cliqué → remove_action(position).
    var view := _vue({"timeline": [INCONNU_ACT, "cuire"]})
    var rows := PlanningPresenter.timeline_rows(_db, view)
    var position := 1
    var intent := PlanningPresenter.remove_action(position)
    assert_eq(int(intent["index"]), int(rows[position]["index"]))
    assert_eq(String(view["you"]["timeline"][int(intent["index"])]), "cuire",
        "cliquer sur « cuire » retire bien « cuire »")

# --- PlanningPresenter.hand_rows : comportement inchangé, désormais explicite ---

func test_main_ignore_une_carte_inconnue():
    var known_card: String = _db.cards.keys()[0]
    var view := _vue({"hand": ["carte_venue_d_ailleurs", known_card]})
    var rows := PlanningPresenter.hand_rows(_db, view)
    assert_eq(rows.size(), 1, "carte inconnue ignorée")
    assert_eq(String(rows[0]["card_id"]), known_card,
        "l'écran renvoie le card_id, pas une position : rien n'est décalé")

# --- ExecutionPresenter ---

func test_progression_survit_a_une_action_inconnue():
    var view := _vue({"timeline": ["cuire", INCONNU_ACT, "cuire"], "exec_index": 1})
    var rows := ExecutionPresenter.timeline_progress(_db, view)
    assert_eq(rows.size(), 3, "aucune étape sautée : le curseur reste aligné")
    assert_eq(String(rows[1]["name"]), PlanningPresenter.unknown_label(INCONNU_ACT))
    assert_eq(String(rows[0]["state"]), "done")
    assert_eq(String(rows[1]["state"]), "current", "le curseur désigne bien l'inconnue")
    assert_eq(String(rows[2]["state"]), "pending")

func test_timeline_adverse_survit_a_une_action_inconnue():
    var opp := {"timeline": [INCONNU_ACT, "cuire"], "exec_index": 0, "dish": {}}
    var view := _vue({}, {"p1": opp})
    var rows := ExecutionPresenter.opponent_rows(_db, view)
    assert_eq(rows.size(), 1)
    var cuire: String = (_db.actions["cuire"] as ActionRes).display_name
    assert_eq(String(rows[0]["timeline_text"]),
        "[%s] → %s" % [PlanningPresenter.unknown_label(INCONNU_ACT), cuire],
        "repli à sa place, marqueur de curseur sur la bonne étape")
