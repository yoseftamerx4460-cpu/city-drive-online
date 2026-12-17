extends RefCounted

## The city's traffic signals.
##
## One clock for the whole city, and the same function decides both what the
## lamps show and what the AI traffic obeys, so the picture and the behaviour
## can never disagree. The cycle is offset by intersection parity, so a street
## of crossings alternates instead of turning every light green at once.
##
## Nothing here is random: given the same clock every client shows the same
## signal, which is what an online build will need.

const GREEN_TIME: float = 14.0
const AMBER_TIME: float = 3.0
const ALL_RED_TIME: float = 1.0
const HALF_CYCLE: float = GREEN_TIME + AMBER_TIME + ALL_RED_TIME
const CYCLE: float = HALF_CYCLE * 2.0

## Crossings are indexed 0..GRID_LAST, so the outermost ring sits on the map
## boundary. A car there arrives from the edge of the world with no room for a
## stop line, so those crossings are give-way, not signalised.
const GRID_LAST: int = 9

const RED: int = 0
const AMBER: int = 1
const GREEN: int = 2

## Seconds on the shared signal clock.
static func now() -> float:
	return float(Time.get_ticks_msec()) / 1000.0

## What the light shows for traffic travelling along `axis` (0 = along x,
## 1 = along z) at the crossing whose grid indices are (ix, iz).
static func signalised(ix: int, iz: int) -> bool:
	return ix > 0 and ix < GRID_LAST and iz > 0 and iz < GRID_LAST

static func state(ix: int, iz: int, axis: int, t: float) -> int:
	if not signalised(ix, iz):
		return GREEN
	var phase: float = fposmod(t + float(posmod(ix + iz, 2)) * HALF_CYCLE, CYCLE)
	# the road running along x owns the first half of the cycle
	var x_road_live: bool = phase < HALF_CYCLE
	var local: float = phase if x_road_live else phase - HALF_CYCLE
	var lit: int = GREEN
	if local >= GREEN_TIME + AMBER_TIME:
		lit = RED
	elif local >= GREEN_TIME:
		lit = AMBER
	var mine: bool = (axis == 0) == x_road_live
	return lit if mine else RED

static func colour(lit: int) -> Color:
	if lit == GREEN:
		return Color(0.18, 1.0, 0.36)
	if lit == AMBER:
		return Color(1.0, 0.68, 0.08)
	return Color(1.0, 0.12, 0.08)

## The same lens, unlit. Dark enough to read as off next to a lit one.
static func dark(lit: int) -> Color:
	if lit == GREEN:
		return Color(0.03, 0.13, 0.06)
	if lit == AMBER:
		return Color(0.15, 0.10, 0.03)
	return Color(0.16, 0.04, 0.04)
