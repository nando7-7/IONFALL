class_name RoundDirector
extends RefCounted
## Round-based team elimination: no respawns during a round; wiping out the
## other team wins it. First to Balance.MODES.rounds_to_win. Server only.

const BREAK_TICKS := 180  ## 3 s between rounds
const ROUND_TICKS := 7200  ## 2 min
const NEVER := 0x7FFFFFFF

var _session: ServerSession
var _next_round_tick: int = 0  ## 0 while a round is being fought
var _round_ends_tick: int = 0


func _init(session: ServerSession) -> void:
	_session = session


## A new match: the first round starts now.
func reset(tick: int) -> void:
	_next_round_tick = 0
	_round_ends_tick = tick + ROUND_TICKS


## A player joining during a round waits for the next one.
func hold(p: SimPlayer) -> void:
	p.state.alive = false
	p.state.move_state = PlayerSimState.Move.DEAD
	p.state.respawn_tick = NEVER


## One tick during PLAYING. Returns the winning team + 1 when the match is
## decided, else 0.
func step() -> int:
	var world := _session.world
	var total := [0, 0]
	var alive := [0, 0]
	for p: SimPlayer in world.players.values():
		var team := clampi(p.team, 0, 1)
		total[team] += 1
		if p.state.alive:
			alive[team] += 1
		else:
			p.state.respawn_tick = NEVER
	if _next_round_tick > 0:
		if world.tick >= _next_round_tick:
			world.projectiles.clear()
			for p: SimPlayer in world.players.values():
				world.respawn(p)
			reset(world.tick)
		return 0
	if total[0] == 0 or total[1] == 0:
		return 0
	var timed_out := world.tick >= _round_ends_tick
	if alive[0] > 0 and alive[1] > 0 and not timed_out:
		return 0
	# The team with more players standing takes the round; a tie scores nothing.
	if alive[0] != alive[1]:
		var winner := 0 if alive[0] > alive[1] else 1
		world.team_scores[winner] += 1
		if world.team_scores[winner] >= Balance.MODES.rounds_to_win:
			return winner + 1
	_next_round_tick = world.tick + BREAK_TICKS
	return 0
