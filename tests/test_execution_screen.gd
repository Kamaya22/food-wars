extends GutTest

# Vérification du ticket food-wars-023 — « Écran d'exécution + révélation du
# jugement » (tâches T7 et T8 du plan 4), MOITIÉ ÉCRAN des critères 1 et 2 :
#
#   1. Progression de la timeline visible pendant l'exécution
#   2. Événements aléatoires annoncés à l'écran
#
# T7 est couverte par tests/test_execution_presenter.gd : la logique pure y est
# verrouillée. T8 est livrée sans un seul test, le plan la tenant pour du câblage —
# et sa checklist manuelle (étape 5, points 6 à 9) est le SEUL contrôle de quatre
# des cinq critères du ticket. Un presenter juste dont personne n'affiche le
# résultat laisse le critère non satisfait avec une suite verte : on câble donc ici
# le trajet complet, sans rendu.
#
#   host_tick / signal events_received → ExecutionScreen → widgets réellement lus
#
# Même modèle que tests/test_planning_screen.gd : l'écran s'abonne à l'identifiant
# global `MatchSession`, c'est-à-dire au nœud autoload ; ces tests pilotent donc le
# singleton, et after_each() le remet à zéro (leave()).

const MATCH_SCENE := "res://presentation/scenes/match.tscn"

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

func _screen() -> ExecutionScreen:
    var s := ExecutionScreen.new()
    add_child_autofree(s)          # déclenche _ready() → abonnement à events_received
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

# La vraie boucle de frame de l'autoload, pompée à la main : même chemin que le jeu.
func _tick(delta: float) -> void:
    MatchSession._process(delta)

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

# Le double-clic de l'utilisateur, sans rendu : ItemList émet item_activated. On
# refuse d'activer une entrée grisée — Godot ne laisse pas sélectionner un item
# désactivé, activer quand même testerait un geste impossible.
func _activate(list: ItemList, text: String) -> void:
    var i := _index_of(list, text)
    assert_gt(i, -1, "entrée « %s » absente de la liste" % text)
    if i < 0:
        return
    assert_false(list.is_item_disabled(i), "entrée « %s » grisée : le double-clic serait sans effet" % text)
    list.item_activated.emit(i)

# Chemin réel d'entrée en exécution : le joueur pose sa timeline et se déclare prêt,
# l'adversaire factice l'étant déjà depuis start_local().
func _enter_execution(timeline: Array) -> void:
    for id in timeline:
        MatchSession.submit(PlanningPresenter.add_action(String(id)))
    MatchSession.submit(PlanningPresenter.toggle_ready(_view()))
    assert_eq(int(_view()["phase"]), GameState.Phase.EXECUTION,
        "prémisse : les deux joueurs prêts font basculer la partie en exécution")

func _set_hand(cards: Array) -> void:
    _state().players["local"].hand = cards.duplicate()

# EventScheduler tire un événement dès que event_timer_left retombe à zéro. La
# fixture n'en contient qu'un, « Coupure de courant », fenêtré sur l'exécution.
func _fire_event() -> void:
    _state().event_timer_left = 0.1
    _tick(1.0)

# =============================================================================
# Critère 1 — Progression de la timeline visible pendant l'exécution
# =============================================================================

func test_critere1_la_timeline_marque_le_fait_le_courant_et_l_a_venir():
    var s := _screen()
    _enter_execution(["cuire", "mixer", "assaisonner"])
    s.refresh(_view())
    assert_true(s._progress.is_inside_tree(),
        "la timeline est réellement dans la hiérarchie affichée")
    assert_eq(_items(s._progress), ["▶ Cuire", "… Mixer", "… Assaisonner"],
        "au démarrage, la première action est en cours et les suivantes en attente")

func test_critere1_la_progression_avance_avec_le_temps_reel_d_execution():
    # Le cœur seul fait avancer le curseur : on ne touche pas exec_index à la main.
    var s := _screen()
    _enter_execution(["cuire", "mixer"])
    s.refresh(_view())
    assert_eq(_items(s._progress), ["▶ Cuire", "… Mixer"])
    _tick(50.0)                       # « cuire » dure 45 s
    s.refresh(_view())
    assert_eq(_items(s._progress), ["✔ Cuire", "▶ Mixer"],
        "la timeline se coche au fil de l'exécution")

func test_critere1_timeline_terminee_plus_aucune_action_en_cours():
    # Cas limite : exec_index au-delà du dernier indice. Tout doit être coché, et
    # surtout aucune ligne ne doit rester marquée « en cours » sur une timeline finie.
    var s := _screen()
    _enter_execution(["mixer"])       # 20 s
    _tick(25.0)
    var view := _view()
    assert_eq(int(view["you"]["exec_index"]), 1,
        "prémisse : le curseur est au-delà du dernier indice de la timeline")
    s.refresh(view)
    assert_eq(_items(s._progress), ["✔ Mixer"], "la seule action est marquée faite")
    for text in _items(s._progress):
        assert_false(String(text).begins_with("▶"),
            "timeline terminée : plus aucune action ne doit être annoncée en cours")

func test_critere1_la_ligne_adversaire_montre_sa_progression_et_jamais_ses_cartes():
    var s := _screen()
    # La timeline adverse est posée par ses propres Intentions, via le transport.
    MatchSession._dummy.send_intent(PlanningPresenter.add_action("cuire"))
    MatchSession._dummy.send_intent(PlanningPresenter.add_action("mixer"))
    _state().players["dummy"].hand = ["card_boost_umami", "card_saboter"]
    _state().players["dummy"].deck = []      # pas de pioche : le compte de main reste lisible
    _enter_execution(["cuire"])
    _tick(50.0)
    s.refresh(_view())
    var text := s._opponent.text
    assert_true(s._opponent.is_inside_tree(), "la ligne adversaire est affichée")
    assert_true(text.contains("Cuire → [Mixer]"),
        "la progression adverse est visible, l'action en cours entre crochets, vu : %s" % text)
    assert_true(text.contains("main : 2"),
        "seul le NOMBRE de cartes adverses est annoncé, vu : %s" % text)
    for secret in ["Umami+", "Sabotage", "card_boost_umami", "card_saboter"]:
        assert_false(text.contains(secret),
            "l'identité des cartes adverses ne doit jamais s'afficher (« %s »)" % secret)

# =============================================================================
# Critère 2 — Événements aléatoires annoncés à l'écran
# =============================================================================

func test_critere2_un_evenement_du_hasard_est_annonce_hors_rafraichissement():
    var s := _screen()
    _enter_execution(["cuire"])
    s.refresh(_view())
    assert_true(s._events.is_inside_tree(), "le journal d'événements est affiché")
    assert_eq(_items(s._events), [], "journal vide tant que rien n'est tombé")
    _fire_event()                     # aucun refresh() entre le tirage et l'assertion
    assert_true(_seen.has("event_fired"), "prémisse : le cœur a bien tiré un événement")
    assert_eq(_items(s._events), ["⚡ Coupure de courant"],
        "l'événement est annoncé par le signal events_received, sans passer par refresh()")

func test_critere2_l_evenement_serait_perdu_sans_le_signal():
    # Un événement est un fait ponctuel : il n'entre pas dans la vue. Un écran qui
    # n'était pas là au moment du tirage ne peut pas le retrouver par refresh().
    var s := _screen()
    _enter_execution(["cuire"])
    _fire_event()
    var late := _screen()
    late.refresh(_view())
    assert_eq(_items(late._events), [],
        "la vue ne porte pas l'événement : refresh() seul ne l'annoncerait jamais")
    assert_eq(_items(s._events), ["⚡ Coupure de courant"],
        "seul l'écran présent au moment du tirage l'a retenu")

func test_critere2_le_journal_survit_aux_rafraichissements_suivants():
    var s := _screen()
    _enter_execution(["cuire"])
    _fire_event()
    _tick(10.0)                       # le plat et le curseur bougent : refresh() redessine
    s.refresh(_view())
    assert_eq(_items(s._events), ["⚡ Coupure de courant"],
        "refresh() ne doit pas effacer le journal des événements déjà annoncés")

func test_critere2_les_evenements_s_empilent_dans_l_ordre_d_arrivee():
    var s := _screen()
    _enter_execution(["cuire"])
    _fire_event()
    _fire_event()
    assert_eq(_items(s._events), ["⚡ Coupure de courant", "⚡ Coupure de courant"],
        "chaque tirage ajoute sa ligne, aucun n'écrase le précédent")

func test_critere2_les_autres_evenements_ne_polluent_pas_le_journal():
    # Le journal n'annonce que ce qui tombe du hasard : ni les coups joués, ni les
    # Intentions refusées — celles-ci ont leur propre retour visuel (food-wars-022).
    var s := _screen()
    _set_hand(["card_boost_umami"])
    _enter_execution(["cuire"])
    MatchSession.submit(PlanningPresenter.play_card("card_boost_umami"))
    MatchSession.submit(PlanningPresenter.add_ingredient("tomate"))   # refusé en exécution
    assert_true(_seen.has("card_played"), "prémisse : une carte a bien été jouée")
    assert_true(_seen.has("intent_rejected"), "prémisse : une Intention a bien été refusée")
    assert_eq(_items(s._events), [],
        "seuls les événements du hasard entrent au journal")

# =============================================================================
# La main reste jouable pendant l'exécution (point 3 de la checklist manuelle) —
# le seul geste que le cœur autorise dans cette phase.
# =============================================================================

func test_le_double_clic_sur_une_carte_l_emet_et_la_retire_de_la_main():
    _set_hand(["card_boost_umami", "card_saboter"])
    var s := _screen()
    _enter_execution(["cuire"])
    s.refresh(_view())
    assert_eq(_items(s._hand), ["Umami+", "Sabotage"], "la main affiche les noms lisibles")
    assert_true(s._hand.is_item_disabled(_index_of(s._hand, "Sabotage")),
        "l'adversaire ne cuit pas : la carte contextuelle reste grisée")
    _activate(s._hand, "Umami+")
    assert_true(_seen.has("card_played"), "le double-clic a émis l'Intention PLAY_CARD")
    assert_eq(_view()["you"]["hand"], ["card_saboter"], "la carte quitte la main")

func test_une_carte_contextuelle_se_degrise_quand_l_action_liee_tourne_chez_la_cible():
    _set_hand(["card_saboter"])
    MatchSession._dummy.send_intent(PlanningPresenter.add_action("cuire"))
    var s := _screen()
    _enter_execution(["mixer"])
    s.refresh(_view())
    var i := _index_of(s._hand, "Sabotage")
    assert_gt(i, -1, "la carte contextuelle est bien listée")
    if i < 0:
        return
    assert_false(s._hand.is_item_disabled(i),
        "l'action liée tourne chez la cible : la carte devient jouable en exécution")

# =============================================================================
# Aiguillage de la coquille — sans lui, aucun de ces écrans n'apparaît jamais
# =============================================================================

func test_la_coquille_aiguille_les_quatre_phases_vers_leurs_ecrans():
    var m := _match_shell()
    var planning: Control = autofree(m._screen_for(GameState.Phase.PLANNING))
    var execution: Control = autofree(m._screen_for(GameState.Phase.EXECUTION))
    var judgment: Control = autofree(m._screen_for(GameState.Phase.JUDGMENT))
    var finished: Control = autofree(m._screen_for(GameState.Phase.FINISHED))
    assert_true(planning is PlanningScreen, "PLANNING → écran de planning")
    assert_true(execution is ExecutionScreen, "EXÉCUTION → écran d'exécution")
    assert_true(judgment is JudgmentScreen, "JUGEMENT → écran de jugement")
    assert_true(finished is JudgmentScreen,
        "TERMINÉ réutilise l'écran de jugement : le verdict reste lisible après le minuteur")

func test_la_coquille_montre_l_ecran_d_execution_des_que_la_phase_bascule():
    var m := _match_shell()
    _enter_execution(["cuire", "mixer"])
    MatchSession.view_updated.emit(_view())
    assert_true(m._screen is ExecutionScreen,
        "la phase EXÉCUTION est aiguillée vers l'écran d'exécution")
    assert_true(m._screen.is_inside_tree(), "l'écran est monté dans la coquille")
    assert_true(m._header.text.contains("EXÉCUTION"), "l'en-tête suit la phase, vu : %s" % m._header.text)
    assert_eq(_items((m._screen as ExecutionScreen)._progress), ["▶ Cuire", "… Mixer"],
        "et la coquille lui a bien transmis la vue")
