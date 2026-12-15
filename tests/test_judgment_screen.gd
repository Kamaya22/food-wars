extends GutTest

# Vérification du ticket food-wars-023 — « Écran d'exécution + révélation du
# jugement » (tâches T7 et T8 du plan 4), MOITIÉ ÉCRAN des critères 3, 4 et 5 :
#
#   3. Les deux plats révélés en phase de jugement
#   4. Détail du score par critère + vainqueur
#   5. Retour au menu / rejouer depuis l'écran de fin
#
# tests/test_judgment_presenter.gd verrouille la logique pure, à qui le local_id est
# PASSÉ EN PARAMÈTRE. L'écran, lui, le lit sur l'autoload : c'est ce couplage-là,
# et l'affichage, que rien ne couvrait. Le plan (T8, étape 5) le renvoyait à une
# vérification manuelle qui n'a pas pu être déroulée.
#
# Le résultat n'est jamais fabriqué à la main : PhaseMachine.enter_judgment fait
# juger la partie par le cœur, et l'écran rend la vue qui en sort.

const MATCH_SCENE := "res://presentation/scenes/match.tscn"
const LOBBY_SCENE := "res://presentation/scenes/lobby.tscn"

var _prod_db: ContentDB = null

func before_all():
    _prod_db = MatchSession.db()

func before_each():
    MatchSession.boot(MatchContent.db())
    MatchSession.start_local(1.0, 1234)

func after_each():
    MatchSession.leave()

func after_all():
    MatchSession.boot(_prod_db)

# --- utilitaires ---

func _screen() -> JudgmentScreen:
    var s := JudgmentScreen.new()
    add_child_autofree(s)
    return s

func _match_shell() -> Control:
    var scene: PackedScene = load(MATCH_SCENE)
    var m: Control = scene.instantiate()
    add_child_autofree(m)
    return m

func _state() -> GameState:
    return MatchSession._session.host_state()

func _view() -> Dictionary:
    return MatchSession.view()

func _tick(delta: float) -> void:
    MatchSession._process(delta)

func _items(list: ItemList) -> Array:
    var out: Array = []
    for i in range(list.item_count):
        out.append(list.get_item_text(i))
    return out

func _find_button(root: Node, label: String) -> Button:
    for c in root.get_children():
        if c is Button and (c as Button).text == label:
            return c
        var found := _find_button(c, label)
        if found != null:
            return found
    return null

# Les deux plats composés par de vraies Intentions, puis jugés par le cœur.
# Les ingrédients de l'adversaire factice passent par son propre NetSession, donc
# par le transport : rien n'est écrit à la main dans l'état.
func _judged(mine: Array, theirs: Array) -> Dictionary:
    for id in mine:
        MatchSession.submit(PlanningPresenter.add_ingredient(String(id)))
    for id in theirs:
        MatchSession._dummy.send_intent(PlanningPresenter.add_ingredient(String(id)))
    PhaseMachine.enter_judgment(MatchSession.db(), _state())
    assert_eq(int(_view()["phase"]), GameState.Phase.JUDGMENT, "prémisse : la partie est jugée")
    return _view()

# Bœuf (umami 5, gras 3) + Tomate (umami 3, acide 4) → umami 8, gras 3, acide 4.
# Critères de la fixture : umami ×1.5, gras ×0.5 → 12.0 + 1.5 = 13.5.
# Sucre (sucre 6) ne marque sur aucun critère → 0.0.
const WINNING := ["boeuf", "tomate"]
const LOSING := ["sucre"]

# =============================================================================
# Critère 3 — Les deux plats révélés en phase de jugement
# =============================================================================

func test_critere3_les_deux_plats_sont_affiches_une_ligne_par_statistique():
    var s := _screen()
    s.refresh(_judged(WINNING, LOSING))
    assert_true(s._dishes.is_inside_tree(), "la comparaison des plats est réellement affichée")
    assert_eq(s._dishes.item_count, Stats.KEYS.size(), "une ligne par statistique")
    assert_eq(_items(s._dishes), [
        "umami — moi 8 / adversaire 0",
        "sucre — moi 0 / adversaire 6",
        "acide — moi 4 / adversaire 0",
        "gras — moi 3 / adversaire 0",
        "amer — moi 0 / adversaire 0",
        "texture — moi 0 / adversaire 0",
    ], "chaque ligne porte les DEUX valeurs : le plat adverse est révélé")

func test_critere3_le_plat_adverse_n_est_pas_une_copie_du_mien():
    # Sur deux plats identiques, l'affichage passerait même si la colonne
    # « adversaire » recopiait la mienne. On les prend donc distincts.
    var s := _screen()
    s.refresh(_judged(WINNING, LOSING))
    var differing := 0
    for text in _items(s._dishes):
        var parts := String(text).split(" / adversaire ")
        if parts.size() == 2 and not String(parts[0]).ends_with(String(parts[1])):
            differing += 1
    assert_gt(differing, 0, "les deux colonnes doivent pouvoir différer")
    assert_true(s._dishes.get_item_text(1).contains("adversaire 6"),
        "le sucre du plat adverse remonte bien jusqu'à l'écran, vu : %s" % s._dishes.get_item_text(1))

func test_critere3_avant_le_jugement_l_ecran_n_annonce_aucun_verdict():
    var s := _screen()
    s.refresh(_view())               # partie encore en planification
    assert_eq(s._outcome.text, "—", "aucun vainqueur tant que le cœur n'a pas jugé")
    assert_eq(s._lines.text, "", "…et aucun score")

# =============================================================================
# Critère 4 — Détail du score par critère + vainqueur
# =============================================================================

func test_critere4_le_detail_du_score_montre_chaque_critere_et_son_poids():
    var s := _screen()
    s.refresh(_judged(WINNING, LOSING))
    assert_true(s._breakdown.is_inside_tree(), "le détail du score est réellement affiché")
    assert_eq(_items(s._breakdown), [
        "gras (×0.5) — moi 1.5 / adversaire 0.0",
        "umami (×1.5) — moi 12.0 / adversaire 0.0",
    ], "une ligne par critère, avec son poids et les points des deux joueurs")

func test_critere4_la_somme_des_points_affiches_egale_le_score_affiche():
    # Ce que la checklist manuelle (T8, point 8) demandait de vérifier à la main :
    # le détail affiché doit retomber sur le score affiché, et sur celui du cœur.
    var s := _screen()
    s.refresh(_judged(WINNING, LOSING))
    var re := RegEx.new()
    re.compile("moi (-?[0-9]+\\.[0-9]+)")
    var total := 0.0
    for text in _items(s._breakdown):
        var m := re.search(String(text))
        assert_not_null(m, "chaque ligne du détail porte les points « moi »")
        if m != null:
            total += float(m.get_string(1))
    var re_score := RegEx.new()
    re_score.compile("Vous : (-?[0-9]+\\.[0-9]+)")
    var shown := re_score.search(s._lines.text)
    assert_not_null(shown, "le score du joueur local est affiché")
    if shown == null:
        return
    assert_almost_eq(total, float(shown.get_string(1)), 0.001,
        "la somme des points affichés doit retomber sur le score affiché")
    assert_almost_eq(total, float(_state().result["scores"]["local"]), 0.001,
        "…et sur le score calculé par le cœur")

func test_critere4_le_vainqueur_est_annonce_avec_les_deux_scores():
    var s := _screen()
    s.refresh(_judged(WINNING, LOSING))
    assert_true(s._outcome.is_inside_tree(), "le verdict est réellement affiché")
    assert_eq(s._outcome.text, "VICTOIRE")
    assert_eq(s._lines.text, "Vous : 13.5\ndummy : 0.0",
        "les deux scores sont lisibles, le joueur local en tête")

func test_critere4_la_defaite_est_annoncee_quand_l_adversaire_l_emporte():
    var s := _screen()
    s.refresh(_judged(LOSING, WINNING))
    assert_eq(s._outcome.text, "DÉFAITE")
    assert_eq(s._lines.text, "Vous : 0.0\ndummy : 13.5")

func test_critere4_l_egalite_est_annoncee_sur_deux_plats_equivalents():
    var s := _screen()
    s.refresh(_judged(WINNING, WINNING))
    assert_eq(s._outcome.text, "ÉGALITÉ", "même plat des deux côtés → aucun vainqueur")

func test_critere4_le_verdict_reste_affiche_apres_la_fin_du_minuteur():
    # La coquille recrée un écran de jugement en phase TERMINÉ : le verdict ne doit
    # pas disparaître au passage.
    var m := _match_shell()
    MatchSession.view_updated.emit(_judged(WINNING, LOSING))
    assert_true(m._screen is JudgmentScreen, "JUGEMENT → écran de jugement")
    assert_eq((m._screen as JudgmentScreen)._outcome.text, "VICTOIRE")
    _tick(70.0)                       # le minuteur de jugement dure 60 s
    assert_eq(int(_view()["phase"]), GameState.Phase.FINISHED, "prémisse : la partie est terminée")
    assert_string_contains(m._header.text, "TERMINÉ")
    assert_true(m._screen is JudgmentScreen, "TERMINÉ garde l'écran de jugement")
    assert_eq((m._screen as JudgmentScreen)._outcome.text, "VICTOIRE",
        "le verdict reste lisible une fois la partie terminée")
    assert_eq((m._screen as JudgmentScreen)._breakdown.item_count, 2,
        "…détail du score compris")

# =============================================================================
# Critère 5 — Retour au menu / rejouer depuis l'écran de fin
# =============================================================================
#
# `_on_back_pressed` fait deux choses : MatchSession.leave(), puis
# get_tree().change_scene_to_file(LOBBY_SCENE). La seconde n'est PAS exercée ici :
# sous gut_cmdln, change_scene_to_file remplacerait la scène courante du run de
# tests. On couvre donc, séparément, tout ce qui la rend sûre — le bouton existe et
# est branché sur ce gestionnaire, la scène visée est chargeable et instanciable —
# puis l'effet de jeu du retour au menu : la session repart de zéro.

func test_critere5_le_bouton_retour_au_menu_est_affiche_et_cable():
    var s := _screen()
    var back := _find_button(s, "Retour au menu")
    assert_not_null(back, "l'écran de fin doit porter un bouton « Retour au menu »")
    if back == null:
        return
    assert_true(back.is_inside_tree(), "le bouton est réellement dans la hiérarchie affichée")
    var targets: Array = []
    for c in back.pressed.get_connections():
        targets.append(String((c["callable"] as Callable).get_method()))
    assert_true(targets.has("_on_back_pressed"),
        "le bouton doit être branché sur le retour au menu, vu : %s" % str(targets))

func test_critere5_la_scene_de_lobby_visee_existe_et_s_instancie():
    assert_eq(JudgmentScreen.LOBBY_SCENE, LOBBY_SCENE)
    assert_true(ResourceLoader.exists(LOBBY_SCENE),
        "change_scene_to_file échouerait sur une scène absente")
    var packed: PackedScene = load(LOBBY_SCENE)
    assert_not_null(packed, "la scène de lobby doit se charger")
    assert_true(packed.can_instantiate(), "…et s'instancier")
    var lobby: Control = packed.instantiate()
    add_child_autofree(lobby)
    assert_not_null(_find_button(lobby, "Partie locale (sans relais)"),
        "le menu d'arrivée propose bien de relancer une partie")

func test_critere5_le_retour_au_menu_remet_la_session_a_zero():
    var s := _screen()
    s.refresh(_judged(WINNING, LOSING))
    MatchSession.leave()              # première moitié de _on_back_pressed
    assert_eq(MatchSession.view(), {}, "plus de session → vue vide")
    assert_eq(MatchSession.local_id(), "", "plus de joueur local")
    assert_null(MatchSession._session, "la partie jugée est relâchée")
    MatchSession._process(0.016)      # la boucle de frame doit rester inerte
    assert_not_null(MatchSession.db(), "le contenu chargé au boot survit au retour au menu")

func test_critere5_on_peut_rejouer_une_partie_neuve_apres_le_retour_au_menu():
    _judged(WINNING, LOSING)
    MatchSession.leave()
    MatchSession.start_local(1.0, 4321)
    var you: Dictionary = MatchSession.view()["you"]
    assert_eq(int(MatchSession.view()["phase"]), GameState.Phase.PLANNING,
        "la nouvelle partie démarre en planification")
    assert_eq(int(you["budget_left"]), 10, "budget plein")
    assert_eq(you["ingredients"], [], "panier vide")
    assert_eq(you["timeline"], [], "timeline vide")
    assert_eq(MatchSession.view()["result"], {}, "aucun verdict traîné de la partie précédente")

# =============================================================================
# Couplage non couvert : l'écran lit MatchSession.local_id()
# =============================================================================

func test_couplage_le_verdict_affiche_est_relatif_au_local_id_de_la_session():
    var view := _judged(WINNING, LOSING)
    var s := _screen()
    s.refresh(view)
    assert_eq(s._outcome.text, "VICTOIRE", "la session dit à l'écran qui est « moi »")
    # Même vue, sans session : local_id() rend "". L'écran annonce alors DÉFAITE au
    # vainqueur, et ne signale rien. On encode la voie dégradée telle qu'elle est —
    # le test suivant montre pourquoi elle reste hors d'atteinte en jeu.
    MatchSession.leave()
    var orphan := _screen()
    orphan.refresh(view)
    assert_eq(orphan._outcome.text, "DÉFAITE",
        "id local vide : le vainqueur se voit annoncer une défaite, sans avertissement")
    assert_eq(orphan._lines.text, "local : 13.5\ndummy : 0.0",
        "…et plus aucune ligne ne dit « Vous »")

func test_couplage_la_voie_degradee_est_hors_d_atteinte_en_jeu():
    # Deux verrous : sans session la vue est vide, et la coquille ignore les vues
    # vides — donc refresh() n'est jamais appelé avec un id local vide. Tant qu'une
    # session existe, local_id() ne l'est pas non plus.
    MatchSession.leave()
    assert_eq(MatchSession.view(), {}, "plus de session → vue vide")
    var m := _match_shell()
    MatchSession.view_updated.emit(MatchSession.view())
    assert_null(m._screen, "la coquille n'instancie aucun écran sur une vue vide")
    assert_eq(m._header.text, "—", "…et n'affiche aucune phase")
    MatchSession.start_local(1.0, 1234)
    assert_ne(MatchSession.local_id(), "",
        "toute session ouverte porte un id local : mode local comme relais")
