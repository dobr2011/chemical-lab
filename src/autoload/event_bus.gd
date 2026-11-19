## EventBus (autoload): сигналы между UI и состоянием игры (NIGHT_PLAN §6.1).
## Ядро сигналов не эмитит — эмитят сцены/автолоады.
extends Node

signal order_accepted(order_id: String)
signal order_closed(order_id: String, passed: bool, quality: int)
signal reagent_poured(reagent_id: String, ml: float)
signal mixture_changed
signal mixture_drained
signal run_started(product_id: String, vessel: String)
signal run_finished(product_id: String, quality: int)
signal run_failed
signal batch_sent(order_id: String, free_run: bool)
signal time_spent(minutes: float)
signal day_started(day: int)
signal day_ended(summary: Dictionary)
signal worker_changed(worker_id: int)
signal upgrade_taken(upgrade_id: String)
signal tutorial_step(step_id: String)
signal sfx_requested(name: String)
signal hover_zone(zone_id: String)
signal note_shown(text: String)
