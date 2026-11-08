extends RefCounted
static func daily_max(score: int, top: int) -> int: return maxi(score, top)
static func valid_wager(wager: int, score: int, top: int, final: bool = false) -> bool:
	return wager >= (0 if final else 5) and wager <= (maxi(0, score) if final else daily_max(score, top))
static func delta(value: int, correct: bool) -> int: return value if correct else -value
