extends RefCounted
const Matcher = preload("res://scripts/answer_matcher.gd")
const Votes = preload("res://scripts/voting.gd")
const Score = preload("res://scripts/scoring.gd")
var s: Dictionary = {}
func start(episode: Dictionary, players: Array, seed_value: int = 42) -> void:
	s = {"schema": 1, "state": "BOARD_SELECT", "episode": episode.duplicate(true), "players": players, "round": 0, "selector": 0, "used": [], "scores": [], "attempted": [], "locked": [], "respondent": -1, "votes": {}, "log": [], "seed": seed_value, "final_wagers": {}, "final_answers": {}, "final_cursor": 0, "remaining": 0.0}
	for p in players: s.scores.append(0)
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	for r in range(2):
		var locations = []
		var explicit = 0
		for c in s.episode.rounds[r].categories:
			for clue in c.clues:
				if clue.get("daily_double", false): explicit += 1
				else: locations.append(clue)
		for n in range(mini(locations.size(), maxi(0, r + 1 - explicit))):
			var ix = rng.randi_range(0, locations.size() - 1)
			locations[ix].daily_double = true
			locations.remove_at(ix)
func event(kind: String, info: Dictionary = {}) -> void:
	s.log.append({"event": kind, "details": info, "sequence": s.log.size()})
func select(c: int, row: int) -> bool:
	if s.state != "BOARD_SELECT": return false
	var clue = s.episode.rounds[s.round].categories[c].clues[row]
	if clue.id in s.used: return false
	s.clue = clue
	s.category = s.episode.rounds[s.round].categories[c].name
	s.used.append(clue.id)
	s.attempted = []
	s.locked = []
	s.respondent = -1
	s.votes = {}
	s.erase("match")
	s.erase("answer")
	s.wager = clue.value
	s.state = "WAGER" if clue.get("daily_double", false) else "CLUE_READING"
	event("select", {"id": clue.id})
	return true
func wager(amount: int) -> bool:
	if s.state != "WAGER" or not Score.valid_wager(amount, s.scores[s.selector], 1000 * (s.round + 1)): return false
	s.wager = amount
	s.respondent = s.selector
	s.state = "CLUE_READING"
	return true
func open_buzzers() -> void:
	if s.state != "CLUE_READING": return
	if s.clue.get("daily_double", false): s.state = "ANSWER_ENTRY"
	else: s.state = "BUZZ_OPEN"
func buzz(player: int, timestamp: int) -> bool:
	if player < 0 or player >= s.players.size(): return false
	if s.state == "CLUE_READING" and not s.clue.get("daily_double", false):
		if not player in s.locked: s.locked.append(player)
		event("early_buzz", {"player": player, "microseconds": timestamp})
		return false
	if s.state != "BUZZ_OPEN" or player in s.locked or player in s.attempted: return false
	s.respondent = player
	s.attempted.append(player)
	s.state = "ANSWER_ENTRY"
	event("buzz", {"player": player, "microseconds": timestamp, "tie_break": "Godot input dispatch order"})
	return true
func answer(text: String, strict: bool = false) -> void:
	if s.state != "ANSWER_ENTRY": return
	s.answer = text
	s.match = Matcher.match_answer(text, s.clue, strict)
	s.votes = {}
	if s.match.exact: resolve(true)
	else: s.state = "ARBITRATION"
func vote(player: int, accept: bool) -> bool:
	if s.state != "ARBITRATION" or player == int(s.respondent) or player < 0 or player >= s.players.size() or s.votes.has(str(player)): return false
	s.votes[str(player)] = accept
	event("vote", {"player": player, "accept": accept})
	return true
func finish_vote() -> void:
	if s.state != "ARBITRATION": return
	var result = Votes.outcome(s.votes, s.match.confidence)
	event("arbitration", result)
	resolve(result.accepted)
func resolve(correct: bool) -> void:
	if not s.state in ["ANSWER_ENTRY", "ARBITRATION"]: return
	s.scores[s.respondent] += Score.delta(s.wager, correct)
	event("award", {"player": s.respondent, "delta": Score.delta(s.wager, correct)})
	s.correct = correct
	if correct:
		s.selector = s.respondent
		s.state = "CLUE_RESOLUTION"
	elif s.clue.get("daily_double", false) or s.attempted.size() + s.locked.size() >= s.players.size():
		s.state = "CLUE_RESOLUTION"
	else:
		s.state = "BUZZ_OPEN"
func expire_buzz() -> void:
	if s.state == "BUZZ_OPEN":
		s.correct = false
		s.state = "CLUE_RESOLUTION"
func next() -> void:
	if s.state != "CLUE_RESOLUTION": return
	var total = 0
	for c in s.episode.rounds[s.round].categories: total += c.clues.size()
	var done = 0
	for c in s.episode.rounds[s.round].categories:
		for clue in c.clues:
			if clue.id in s.used: done += 1
	if done < total:
		s.state = "BOARD_SELECT"
	elif s.round == 0:
		s.round = 1
		s.selector = s.scores.find(s.scores.min())
		s.state = "BOARD_SELECT"
	else:
		s.eligible = []
		for p in range(s.players.size()):
			if s.scores[p] > 0: s.eligible.append(p)
		s.final_cursor = 0
		s.state = "RESULTS" if s.eligible.is_empty() else "FINAL_WAGER"
func final_wager(amount: int) -> bool:
	if s.state != "FINAL_WAGER": return false
	var p = s.eligible[s.final_cursor]
	if not Score.valid_wager(amount, s.scores[p], 0, true): return false
	s.final_wagers[str(p)] = amount
	s.final_cursor += 1
	if s.final_cursor >= s.eligible.size():
		s.final_cursor = 0
		s.state = "FINAL_RESPONSE"
	return true
func final_answer(text: String) -> void:
	if s.state != "FINAL_RESPONSE": return
	var p = s.eligible[s.final_cursor]
	s.final_answers[str(p)] = text
	s.final_cursor += 1
	if s.final_cursor >= s.eligible.size():
		s.final_cursor = 0
		s.state = "FINAL_REVEAL"
func final_reveal(correct: bool) -> void:
	if s.state != "FINAL_REVEAL": return
	var p = s.eligible[s.final_cursor]
	var amount = int(s.final_wagers[str(p)])
	s.scores[p] += Score.delta(amount, correct)
	event("final_award", {"player": p, "delta": Score.delta(amount, correct)})
	s.final_cursor += 1
	if s.final_cursor >= s.eligible.size(): s.state = "RESULTS"
