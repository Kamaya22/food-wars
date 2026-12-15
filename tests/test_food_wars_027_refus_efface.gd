extends GutTest

# Régression du ticket food-wars-027 — « Le message « Action refusée » de l'écran
# de planning n'est jamais effacé ».
#
# Comportement retenu :
#   - le message de refus est un retour PONCTUEL : il s'efface au premier
#     `refresh` dont la signature de vue diffère de celle relevée au moment du
#     refus, c'est-à-dire dès que l'état a réellement avancé ;
#   - un `refresh` qui ne change que le minuteur (signature identique) le laisse ;
#   - un second refus au motif identique, alors que le premier est encore affiché,
#     change l'écran : un compteur « (×2) », « (×3) »… est ajouté. Après un
#     effacement, le refus réapparaît sans compteur.
#
# Comme tests/test_planning_screen.gd, ces tests pilotent l'autoload MatchSession
# (partie locale, synchrone) et le remettent à zéro après chaque test.

const REFUS_INCONNU := "Action refusée : ingrédient inconnu: inexistant"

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

func _screen() -> PlanningScreen:
    var s := PlanningScreen.new()
    add_child_autofree(s)          # déclenche _ready() → abonnement à events_received
    s.refresh(MatchSession.view())
    return s

func _submit(intent: Dictionary) -> void:
    MatchSession.submit(intent)

func _refuser() -> void:
    _submit(PlanningPresenter.add_ingredient("inexistant"))

# =============================================================================
# Étapes de reproduction du ticket
# =============================================================================

func test_le_refus_s_efface_apres_une_action_valide_suivie_d_un_refresh():
    var s := _screen()
    _refuser()
    assert_eq(s._rejection.text, REFUS_INCONNU, "étape 3 : le refus est affiché")
    _submit(PlanningPresenter.add_ingredient("tomate"))
    s.refresh(MatchSession.view())
    assert_eq(MatchSession.view()["you"]["ingredients"], ["tomate"], "l'action valide est passée")
    assert_eq(s._rejection.text, "", "étape 5 : l'état a avancé, le reproche périmé disparaît")

func test_le_refus_s_efface_apres_un_retrait_suivi_d_un_refresh():
    var s := _screen()
    _submit(PlanningPresenter.add_ingredient("tomate"))
    s.refresh(MatchSession.view())
    _refuser()
    assert_eq(s._rejection.text, REFUS_INCONNU)
    _submit(PlanningPresenter.remove_ingredient(0))
    s.refresh(MatchSession.view())
    assert_eq(s._rejection.text, "", "un retrait fait aussi avancer l'état : le refus s'efface")

# =============================================================================
# Ce qui ne doit PAS effacer le refus
# =============================================================================

func test_un_refresh_sans_changement_d_etat_garde_le_refus():
    # MatchSession émet une vue à chaque frame : si le refus tombait au premier
    # refresh venu, il ne survivrait pas une frame et le joueur ne le lirait jamais.
    var s := _screen()
    _refuser()
    s.refresh(MatchSession.view())
    var state: GameState = MatchSession._session.host_state()
    state.phase_time_left -= 5.0
    s.refresh(MatchSession.view())
    assert_eq(s._rejection.text, REFUS_INCONNU, "seul le minuteur a bougé : le refus reste lisible")

func test_un_refus_qui_suit_une_action_valide_dans_la_meme_frame_survit_au_refresh():
    # L'écran n'a pas encore redessiné l'action valide quand le refus arrive. Le
    # refresh suivant change bien la signature affichée, mais l'état n'a pas bougé
    # DEPUIS le refus : celui-ci doit rester.
    var s := _screen()
    _submit(PlanningPresenter.add_ingredient("tomate"))
    _refuser()
    s.refresh(MatchSession.view())
    assert_eq(s._rejection.text, REFUS_INCONNU,
        "le refus est postérieur au dernier changement d'état : il reste affiché")

# =============================================================================
# Un second refus identique se distingue du premier
# =============================================================================

func test_un_second_refus_identique_apres_effacement_reapparait():
    var s := _screen()
    _refuser()
    _submit(PlanningPresenter.add_ingredient("tomate"))
    s.refresh(MatchSession.view())
    assert_eq(s._rejection.text, "")
    _refuser()
    assert_eq(s._rejection.text, REFUS_INCONNU, "le même refus réapparaît, sans compteur")

func test_un_second_refus_identique_consecutif_change_l_ecran():
    var s := _screen()
    _refuser()
    var premier := s._rejection.text
    _refuser()
    assert_ne(s._rejection.text, premier, "le second refus identique est visible à l'écran")
    assert_eq(s._rejection.text, REFUS_INCONNU + " (×2)")
    _refuser()
    assert_eq(s._rejection.text, REFUS_INCONNU + " (×3)")

func test_un_refus_de_motif_different_remplace_et_remet_le_compteur_a_zero():
    var s := _screen()
    _refuser()
    _refuser()
    assert_eq(s._rejection.text, REFUS_INCONNU + " (×2)")
    _submit(PlanningPresenter.remove_ingredient(5))     # panier vide : index invalide
    assert_eq(s._rejection.text, "Action refusée : index d'ingrédient invalide",
        "nouveau motif : il remplace l'ancien, sans compteur hérité")
    _refuser()
    assert_eq(s._rejection.text, REFUS_INCONNU,
        "retour à l'ancien motif : c'est un premier refus, pas un troisième")
