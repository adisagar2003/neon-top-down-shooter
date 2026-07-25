extends Node
##
## Global signal hub — the game's Observer channel.
##
## HARD RULE: this file declares signals and NOTHING else. No state, no helper
## methods, no logic. The moment it grows a variable it becomes a god object and
## every system starts depending on its internals instead of on messages.
##
## What belongs here: facts other systems care about ("an enemy died"). What does
## NOT: high-frequency plumbing between two nodes that already know each other,
## and anything a direct service call expresses better (see Vfx / Audio).
##

# --- Run lifecycle -----------------------------------------------------------
signal run_started
signal run_ended(summary: Dictionary)          # {score, kills, wave, reason}

# --- Scoreboard --------------------------------------------------------------
signal score_changed(score: int)
signal combo_changed(multiplier: int, fraction_remaining: float)
signal kills_changed(kills: int)

# --- Waves -------------------------------------------------------------------
signal wave_started(index: int, enemy_count: int)
signal wave_cleared(index: int)

# --- Player ------------------------------------------------------------------
signal player_health_changed(current: float, maximum: float)
signal player_damaged(amount: float)
signal player_died
signal player_dashed

# --- Enemies -----------------------------------------------------------------
signal enemy_died(position: Vector3, score_value: int)
signal enemies_remaining_changed(count: int)

# --- Presentation ------------------------------------------------------------
signal camera_shake_requested(strength: float)
signal toast_requested(text: String)
