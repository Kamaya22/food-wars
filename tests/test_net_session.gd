extends GutTest

var _db: ContentDB

func before_all():
    _db = MatchContent.db()

func _wire() -> Dictionary:
    # Hôte "p0" + invité "p1" reliés par un transport en mémoire.
    var state := GameCore.start_match(_db, _db.match_config, 2024, ["p0", "p1"])
    var pair := InMemoryTransport.pair("p0", "p1")
    var host := NetSession.create_host(_db, state, pair[0], "p0", ["p1"])
    var guest := NetSession.create_guest(_db, pair[1], "p1", "p0")
    return {"state": state, "host": host, "guest": guest}

func test_guest_intent_reaches_host_and_snapshot_returns():
    var w := _wire()
    var guest: NetSession = w.guest
    var host: NetSession = w.host
    var seq := guest.send_intent({"type": Intents.ADD_INGREDIENT, "ingredient_id": "citron"})
    assert_eq(seq, 1)
    # Le transport est synchrone : l'invité a déjà reçu son snapshot autoritaire.
    assert_eq(guest.reconciler.current_view(), host.host_view_for("p1"))
    assert_eq(guest.reconciler.pending_count(), 0, "l'intent traité est acké → file vidée")

func test_host_local_intent_broadcasts_to_guest():
    var w := _wire()
    var host: NetSession = w.host
    var guest: NetSession = w.guest
    host.host_apply_local({"type": Intents.ADD_INGREDIENT, "ingredient_id": "boeuf"})
    var opp: Dictionary = guest.reconciler.current_view().opponents["p0"]
    assert_true("boeuf" in opp.ingredients, "l'invité voit l'ingrédient public de l'hôte")

func test_invalid_guest_intent_is_corrected():
    var w := _wire()
    var guest: NetSession = w.guest
    var host: NetSession = w.host
    guest.send_intent({"type": "type_bidon"})   # forme invalide → rejet côté hôte
    assert_eq(guest.reconciler.pending_count(), 0, "intent rejeté acké → rollback")
    assert_eq(guest.reconciler.current_view(), host.host_view_for("p1"),
        "la vue de l'invité reste l'état autoritaire (inchangé)")

func test_host_tick_broadcasts_snapshot():
    var w := _wire()
    var host: NetSession = w.host
    var guest: NetSession = w.guest
    var before := guest.reconciler.current_tick_id()
    host.host_tick(1.0)
    assert_gt(guest.reconciler.current_tick_id(), before, "un tick diffuse un nouveau snapshot")

func test_guest_receives_events():
    var w := _wire()
    var host: NetSession = w.host
    var guest: NetSession = w.guest
    host.host_apply_local({"type": Intents.SET_READY, "ready": true})
    assert_true(guest.last_events.size() >= 1, "les events sont transmis à l'invité")

func test_host_emits_aborted_on_peer_disconnect():
    # peer_disconnected est désormais TERMINAL côté hôte.
    var w := _wire()
    var host: NetSession = w.host
    var aborted: Array = []
    host.session_aborted.connect(func(reason): aborted.append(reason))
    (w.guest.transport() as InMemoryTransport).drop()
    assert_eq(aborted, ["peer_lost"])

func test_host_emits_paused_on_peer_suspended():
    var w := _wire()
    var host: NetSession = w.host
    var paused: Array = []
    host.session_paused.connect(func(pid): paused.append(pid))
    (w.host.transport() as InMemoryTransport).emit_suspended("p1")
    assert_eq(paused, ["p1"])

func test_host_resync_rebroadcasts_current_view():
    var w := _wire()
    var host: NetSession = w.host
    var guest: NetSession = w.guest
    host.host_apply_local({"type": Intents.ADD_INGREDIENT, "ingredient_id": "boeuf"})
    var before := guest.reconciler.current_tick_id()
    host.host_resync()
    assert_gt(guest.reconciler.current_tick_id(), before, "resync diffuse un nouveau snapshot")
    assert_eq(guest.reconciler.current_view(), host.host_view_for("p1"))

func test_host_resume_triggers_resync_and_signal():
    var w := _wire()
    var host: NetSession = w.host
    var guest: NetSession = w.guest
    var resumed: Array = []
    host.session_resumed.connect(func(pid): resumed.append(pid))
    var before := guest.reconciler.current_tick_id()
    (w.host.transport() as InMemoryTransport).emit_resumed("p1")
    assert_eq(resumed, ["p1"])
    assert_gt(guest.reconciler.current_tick_id(), before, "la reprise resynchronise l'invité")

func test_poll_delegates_to_transport():
    var w := _wire()
    var host: NetSession = w.host
    host.poll(0.016)   # passe-plat vers un transport no-op : ne doit pas planter
    assert_true(true)

func test_guest_emits_aborted_on_host_drop():
    var w := _wire()
    var guest: NetSession = w.guest
    var aborted: Array = []
    guest.session_aborted.connect(func(reason): aborted.append(reason))
    (w.host.transport() as InMemoryTransport).drop()
    assert_eq(aborted, ["host_disconnected"])

# --- events_produced : l'hôte voit enfin ses propres événements (plan 4, T2) ---
#
# Avant ce signal, host_apply_local et host_tick diffusaient res.events puis les
# jetaient : l'hôte ne pouvait afficher ni judged, ni match_finished, ni
# intent_rejected. L'invité, lui, les recevait par KIND_EVENTS. Le signal remet les
# deux côtés sur le même flux.

func test_hote_emet_events_produced_sur_intent_local():
    var state := GameCore.start_match(_db, _db.match_config, 7, ["p0", "p1"])
    var pair := InMemoryTransport.pair("p0", "p1")
    var host := NetSession.create_host(_db, state, pair[0], "p0", ["p1"])
    var seen: Array = []
    host.events_produced.connect(func(evs): seen.append_array(evs))
    host.host_apply_local({"type": Intents.ADD_INGREDIENT, "ingredient_id": "tomate"})
    assert_eq(seen.size(), 1, "l'hôte reçoit son propre événement")
    assert_eq(String(seen[0]["type"]), "ingredient_added")

func test_invite_emet_events_produced_sur_message_events():
    var state := GameCore.start_match(_db, _db.match_config, 7, ["p0", "p1"])
    var pair := InMemoryTransport.pair("p0", "p1")
    var host := NetSession.create_host(_db, state, pair[0], "p0", ["p1"])
    var guest := NetSession.create_guest(_db, pair[1], "p1", "p0")
    var seen: Array = []
    guest.events_produced.connect(func(evs): seen.append_array(evs))
    host.host_apply_local({"type": Intents.ADD_ACTION, "action_id": "cuire"})
    assert_eq(seen.size(), 1, "l'invité reçoit le même flux")
    assert_eq(String(seen[0]["type"]), "action_added")

func test_events_produced_ne_part_pas_sur_liste_vide():
    var state := GameCore.start_match(_db, _db.match_config, 7, ["p0", "p1"])
    var pair := InMemoryTransport.pair("p0", "p1")
    var host := NetSession.create_host(_db, state, pair[0], "p0", ["p1"])
    var count := [0]
    host.events_produced.connect(func(_evs): count[0] += 1)
    host.host_resync()   # _broadcast([]) : resync sans événement
    assert_eq(count[0], 0, "un resync vide ne doit pas réveiller l'UI")
