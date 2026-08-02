extends GutTest

# Vérification du ticket food-wars-022 — « Écran de planning jouable :
# ingrédients, timeline, main de cartes » (tâches T5 et T6 du plan 4).
#
# T5 est déjà couverte par tests/test_planning_presenter.gd et
# tests/test_view_signature.gd : la logique pure y est verrouillée. Ce qui ne
# l'était nulle part, c'est la MOITIÉ ÉCRAN des cinq critères — un presenter juste
# dont personne n'affiche le résultat laisse le critère non satisfait avec une
# suite verte. On câble donc ici le trajet complet, sans rendu :
#
#   double-clic (item_activated) → PlanningScreen → Intention → MatchSession
#     → NetSession → GameCore → nouvelle vue → refresh() → widgets
#
# Le plan (T6, étape 4, point 8) déclarait le dernier critère — « Intention
# refusée par l'hôte = retour visuel » — vérifiable manuellement seulement. C'est
# faux : le rejet est un événement du cœur (`GameCore._reject`) relayé par
# `NetSession.events_produced` puis par le signal `MatchSession.events_received`,
# tous synchrones. Les deux derniers tests l'exercent headless, y compris le cas
# réaliste du double-clic sur une vue en retard.
#
# Comme lobby.gd, planning_screen.gd s'abonne à l'identifiant global
# `MatchSession`, c'est-à-dire au nœud autoload : ces tests pilotent donc le
# singleton, et after_each() le remet à zéro (leave()).

var _prod_db: ContentDB = null
var _seen: Array = []

func before_all():
    # L'autoload a chargé le contenu de PRODUCTION dans son _ready(). On le met de
    # côté pour le rendre intact aux suites suivantes : ici on joue sur la fixture.
    _prod_db = MatchSession.db()

func before_each():
    _seen.clear()
    MatchSession.boot(MatchContent.db())
    MatchSession.start_local(1.0, 1234)
    MatchSession.events_received.connect(_record)

func after_each():
    MatchSession.events_received.disconnect(_record)
    # Le singleton est partagé par tout le run : sans leave(), son _process()
    # continuerait à faire tourner la partie locale à chaque frame.
    MatchSession.leave()

func after_all():
    MatchSession.boot(_prod_db)

func _record(events: Array) -> void:
    for e in events:
        _seen.append(String(e.get("type", "")))

# --- utilitaires ---

func _screen() -> PlanningScreen:
    var s := PlanningScreen.new()
    add_child_autofree(s)          # déclenche _ready() → abonnement à events_received
    s.refresh(_view())
    return s

func _view() -> Dictionary:
    return MatchSession.view()

func _items(list: ItemList) -> Array:
    var out: Array = []
    for i in range(list.item_count):
        out.append(list.get_item_text(i))
    return out

func _index_of(list: ItemList, text: String) -> int:
    for i in range(list.item_count):
        if list.get_item_text(i) == text:
            return i
    return -1

# Le double-clic de l'utilisateur, sans rendu : ItemList émet item_activated.
# On refuse d'activer une entrée grisée — Godot ne laisse pas sélectionner un item
# désactivé, activer quand même testerait un geste impossible.
func _activate(list: ItemList, text: String) -> void:
    var i := _index_of(list, text)
    assert_gt(i, -1, "entrée « %s » absente de la liste" % text)
    if i < 0:
        return
    assert_false(list.is_item_disabled(i), "entrée « %s » grisée : le double-clic serait sans effet" % text)
    list.item_activated.emit(i)

func _submit(intent: Dictionary) -> void:
    MatchSession.submit(intent)

func _spend(ids: Array) -> void:
    for id in ids:
        _submit(PlanningPresenter.add_ingredient(String(id)))

func _set_hand(cards: Array) -> void:
    MatchSession._session.host_state().players[MatchSession.local_id()].hand = cards.duplicate()

# État INDÉPENDANT de la session, pour prouver que l'écran affiche la vue qu'on lui
# donne et rien d'autre. La vue passe toujours par GameCore.get_view.
func _fresh_state() -> GameState:
    var db := MatchSession.db()
    return GameCore.start_match(db, db.match_config, 7, ["p0", "p1"])

func _view_of(state: GameState) -> Dictionary:
    return GameCore.get_view(MatchSession.db(), state, "p0")

func _apply(state: GameState, intent: Dictionary) -> void:
    GameCore.apply_intent(MatchSession.db(), state, "p0", intent)

# =============================================================================
# Critère 1 — Pose d'ingrédients avec budget restant visible
# =============================================================================

func test_critere1_le_budget_restant_est_affiche_des_l_ouverture():
    var s := _screen()
    assert_true(s._budget.is_inside_tree(), "le budget est réellement dans la hiérarchie affichée")
    assert_eq(s._budget.text, "Budget restant : 10")
    assert_eq(_items(s._catalog), ["Bœuf (3)", "Citron (1)", "Sucre (1)", "Tomate (2)"],
        "le catalogue affiche chaque ingrédient et son coût")

func test_critere1_poser_un_ingredient_decremente_le_budget_et_remplit_le_panier():
    var s := _screen()
    _activate(s._catalog, "Tomate (2)")
    assert_eq(_view()["you"]["ingredients"], ["tomate"], "le double-clic a bien posé l'ingrédient")
    s.refresh(_view())
    assert_eq(s._budget.text, "Budget restant : 8", "le budget restant suit la pose")
    assert_eq(_items(s._chosen), ["Tomate (2)"], "l'ingrédient posé apparaît dans le panier")

func test_critere1_retirer_du_panier_rend_le_budget():
    var s := _screen()
    _activate(s._catalog, "Bœuf (3)")
    s.refresh(_view())
    _activate(s._chosen, "Bœuf (3)")
    s.refresh(_view())
    assert_eq(_items(s._chosen), [], "le panier est vidé")
    assert_eq(s._budget.text, "Budget restant : 10", "le budget est rendu")

func test_critere1_les_ingredients_hors_budget_sont_grises():
    var s := _screen()
    _spend(["boeuf", "boeuf", "boeuf"])          # 3 × 3 → il reste 1
    s.refresh(_view())
    assert_eq(s._budget.text, "Budget restant : 1")
    assert_true(s._catalog.is_item_disabled(_index_of(s._catalog, "Tomate (2)")),
        "tomate coûte 2, budget 1 → grisée")
    assert_false(s._catalog.is_item_disabled(_index_of(s._catalog, "Sucre (1)")),
        "sucre coûte 1, budget 1 → toujours posable")

func test_critere1_a_la_limite_d_ingredients_tout_le_catalogue_est_grise():
    var s := _screen()
    _spend(["sucre", "sucre", "sucre", "citron", "citron", "citron"])   # 6 ingrédients, budget 4
    s.refresh(_view())
    assert_eq(s._budget.text, "Budget restant : 4", "il reste du budget : c'est bien la LIMITE qui bloque")
    for i in range(s._catalog.item_count):
        assert_true(s._catalog.is_item_disabled(i),
            "6 ingrédients posés : « %s » doit être grisé" % s._catalog.get_item_text(i))

# =============================================================================
# Critère 2 — Placement d'actions sur la timeline
# =============================================================================

func test_critere2_les_actions_se_placent_numerotees_sur_la_timeline():
    var s := _screen()
    _activate(s._actions, "Cuire")
    s.refresh(_view())
    _activate(s._actions, "Mixer")
    s.refresh(_view())
    assert_eq(_view()["you"]["timeline"], ["cuire", "mixer"], "les deux actions sont dans l'état")
    assert_eq(_items(s._timeline), ["1. Cuire", "2. Mixer"],
        "la timeline est ordonnée et numérotée à l'écran")

func test_critere2_double_clic_sur_la_timeline_retire_l_action():
    var s := _screen()
    _activate(s._actions, "Cuire")
    s.refresh(_view())
    _activate(s._actions, "Mixer")
    s.refresh(_view())
    _activate(s._timeline, "1. Cuire")
    s.refresh(_view())
    assert_eq(_view()["you"]["timeline"], ["mixer"], "c'est bien la première action qui part")
    assert_eq(_items(s._timeline), ["1. Mixer"], "la numérotation est recalculée")

func test_critere2_a_la_limite_le_catalogue_d_actions_est_grise():
    var s := _screen()
    for i in range(6):
        _submit(PlanningPresenter.add_action("cuire"))
    s.refresh(_view())
    assert_eq((_view()["you"]["timeline"] as Array).size(), 6)
    for i in range(s._actions.item_count):
        assert_true(s._actions.is_item_disabled(i),
            "6 actions posées : « %s » doit être grisée" % s._actions.get_item_text(i))

# =============================================================================
# Critère 3 — Main de cartes jouable (globales et contextuelles)
# =============================================================================

func test_critere3_la_main_distingue_les_cartes_globales_des_contextuelles():
    _set_hand(["card_boost_umami", "card_saboter"])
    var s := _screen()
    assert_eq(_items(s._hand), ["Umami+", "Sabotage"], "la main affiche les noms lisibles")
    assert_false(s._hand.is_item_disabled(_index_of(s._hand, "Umami+")),
        "carte globale : jouable en planification")
    var contextual := _index_of(s._hand, "Sabotage")
    assert_true(s._hand.is_item_disabled(contextual),
        "carte contextuelle : injouable en planification")
    assert_eq(s._hand.get_item_tooltip(contextual),
        "carte contextuelle jouable seulement en exécution",
        "le motif du refus est offert en infobulle")

func test_critere3_jouer_une_carte_globale_l_emet_et_la_retire_de_la_main():
    _set_hand(["card_boost_umami", "card_saboter"])
    var s := _screen()
    var dish_before := s._dish.text
    _activate(s._hand, "Umami+")
    assert_true(_seen.has("card_played"), "le double-clic a émis l'Intention PLAY_CARD")
    assert_eq(_view()["you"]["hand"], ["card_saboter"], "la carte quitte la main")
    s.refresh(_view())
    assert_eq(_items(s._hand), ["Sabotage"], "l'écran ne montre plus que la carte restante")
    assert_ne(s._dish.text, dish_before, "l'effet de la carte se lit sur la ligne « Plat »")

func test_critere3_une_carte_contextuelle_s_active_quand_son_action_est_en_cours():
    # Prouve que la jouabilité affichée vient du view-model et n'est pas figée :
    # même écran, vue d'exécution où « cuire » tourne chez l'adversaire.
    var state := _fresh_state()
    state.players["p0"].hand = ["card_saboter"]
    state.players["p1"].timeline = ["cuire"]
    state.players["p1"].exec_index = 0
    state.phase = GameState.Phase.EXECUTION
    var s := _screen()
    s.refresh(_view_of(state))
    var i := _index_of(s._hand, "Sabotage")
    assert_gt(i, -1, "la carte contextuelle est bien listée")
    assert_false(s._hand.is_item_disabled(i),
        "l'action liée est en cours sur la cible : la carte devient jouable")

# =============================================================================
# Critère 4 — Chaque interaction émet une Intention ; l'état affiché vient du
#             view-model
# =============================================================================

func test_critere4_chaque_geste_emet_l_intention_correspondante():
    var s := _screen()
    _activate(s._catalog, "Tomate (2)")
    s.refresh(_view())
    _activate(s._chosen, "Tomate (2)")
    s.refresh(_view())
    _activate(s._actions, "Cuire")
    s.refresh(_view())
    _activate(s._timeline, "1. Cuire")
    s.refresh(_view())
    s._ready_btn.pressed.emit()
    # Les événements sont ceux que le CŒUR produit en réponse à chaque Intention :
    # les recevoir prouve que le geste a traversé MatchSession.submit().
    assert_eq(_seen.slice(0, 4),
        ["ingredient_added", "ingredient_removed", "action_added", "action_removed"],
        "chaque double-clic a traversé le cœur sous forme d'Intention")
    assert_true(_seen.has("ready_changed"), "le bouton prêt émet SET_READY")

func test_critere4_l_etat_affiche_vient_de_la_vue_passee_a_refresh():
    var s := _screen()
    assert_eq(_items(s._chosen), [], "la session est vierge")
    var other := _fresh_state()
    _apply(other, PlanningPresenter.add_ingredient("boeuf"))
    _apply(other, PlanningPresenter.add_action("mixer"))
    s.refresh(_view_of(other))
    assert_eq(s._budget.text, "Budget restant : 7", "l'écran affiche la vue qu'on lui donne…")
    assert_eq(_items(s._chosen), ["Bœuf (3)"])
    assert_eq(_items(s._timeline), ["1. Mixer"])
    assert_eq(_view()["you"]["ingredients"], [],
        "…et la session n'a pas bougé : l'écran ne calcule rien, il rend un view-model")

func test_critere4_le_libelle_du_bouton_pret_vient_de_la_vue():
    var s := _screen()
    assert_eq(s._ready_btn.text, "Je suis prêt")
    var other := _fresh_state()
    other.players["p0"].ready = true
    s.refresh(_view_of(other))
    assert_eq(s._ready_btn.text, "Annuler prêt", "le libellé bascule avec l'état de la vue")

func test_critere4_le_minuteur_seul_ne_redessine_pas_et_les_index_restent_en_phase():
    # refresh() se coupe court quand la signature de vue n'a pas bougé. Le piège
    # gardé ici : les tableaux d'ids parallèles (_catalog_ids, _action_ids) sont
    # remplis par refresh() — s'ils pouvaient se désynchroniser des ItemList, un
    # double-clic poserait le mauvais ingrédient.
    var s := _screen()
    var catalog_before := _items(s._catalog)
    var state: GameState = MatchSession._session.host_state()
    state.phase_time_left -= 5.0
    s.refresh(_view())
    assert_eq(_items(s._catalog), catalog_before, "seul le minuteur a bougé : rien n'est redessiné")
    _activate(s._catalog, "Citron (1)")
    assert_eq(_view()["you"]["ingredients"], ["citron"],
        "l'index cliqué désigne toujours le bon ingrédient")
    s.refresh(_view())
    _activate(s._actions, "Assaisonner")
    assert_eq(_view()["you"]["timeline"], ["assaisonner"],
        "idem côté actions après une reconstruction complète")

# =============================================================================
# Critère 5 — Intention refusée par l'hôte = retour visuel
# =============================================================================

func test_critere5_une_intention_refusee_affiche_le_motif_rendu_par_le_coeur():
    var s := _screen()
    assert_true(s._rejection.is_inside_tree(), "le label de refus est dans la hiérarchie affichée")
    assert_eq(s._rejection.text, "", "aucun message tant que rien n'est refusé")
    _submit(PlanningPresenter.add_ingredient("inexistant"))
    assert_true(_seen.has("intent_rejected"), "le cœur a bien refusé l'Intention")
    assert_eq(s._rejection.text, "Action refusée : ingrédient inconnu: inexistant",
        "le motif du cœur remonte tel quel à l'écran")

func test_critere5_un_double_clic_refuse_laisse_l_etat_intact_et_affiche_le_refus():
    # Cas réaliste du refus par l'hôte : l'écran rend une vue en retard (chez
    # l'invité, la vue est celle du dernier snapshot). L'entrée est donc encore
    # cliquable alors que le budget est déjà épuisé côté hôte.
    var s := _screen()                                   # vue à budget 10
    _spend(["boeuf", "boeuf", "boeuf", "sucre"])         # budget réellement à 0
    assert_eq(int(_view()["you"]["budget_left"]), 0)
    _seen.clear()
    _activate(s._catalog, "Tomate (2)")                  # l'écran croit encore pouvoir
    assert_eq(_seen, ["intent_rejected"], "l'hôte a refusé l'Intention, et rien d'autre")
    assert_eq(s._rejection.text, "Action refusée : budget insuffisant",
        "le refus de l'hôte produit un retour visuel")
    assert_eq((_view()["you"]["ingredients"] as Array).size(), 4,
        "l'état n'a pas bougé : aucun ingrédient fantôme")
