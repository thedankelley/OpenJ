extends SceneTree
const Game = preload("res://scripts/game.gd")
const Matcher = preload("res://scripts/answer_matcher.gd")
const Vote = preload("res://scripts/voting.gd")
const Score = preload("res://scripts/scoring.gd")
const Validator = preload("res://scripts/pack_validator.gd")
var checks = 0
var failures = 0
func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", message)
func _initialize() -> void:
	var e = JSON.parse_string(FileAccess.get_file_as_string("res://data/packs/sample_original/episodes/episode_0001.json"))
	check(Validator.episode(e).is_empty(), "sample validation")
	var q = {"canonical_answer": "Mars", "accepted_variants": ["the planet Mars"]}
	check(Matcher.match_answer("What is MARS?", q).exact, "question prefix")
	check(Matcher.match_answer("the planet Mars", q).exact, "alias")
	check(not Matcher.match_answer("Venus", q).exact, "wrong planet")
	check(not Matcher.match_answer("Marsupial", q).exact, "substring")
	check(not Matcher.match_answer("Mars", q, true).exact, "strict question form")
	check(Matcher.match_answer("1968", {"canonical_answer":"1969"}).confidence <= 0.4, "number protection")
	check(Matcher.match_answer("is not", {"canonical_answer":"is"}).confidence <= 0.4, "negation protection")
	check(Vote.outcome({"0":true,"1":false},0.801).accepted, "tie > .8")
	check(not Vote.outcome({"0":true,"1":false},0.8).accepted, "tie exactly .8")
	check(Vote.outcome({"0":true,"1":true,"2":false},0.1).accepted, "majority overrides confidence")
	check(not Vote.outcome({"0":false},0.99).accepted, "rejection majority")
	check(Vote.outcome({},0.801).accepted, "no votes fallback")
	check(not Vote.outcome({},0.8).accepted, "no votes boundary")
	check(Score.valid_wager(1000,-500,1000), "DD negative score limit")
	check(not Score.valid_wager(1001,-500,1000), "DD over limit")
	check(not Score.valid_wager(4,1000,1000), "DD minimum")
	check(Score.valid_wager(0,500,0,true), "final zero")
	for n in [1,3,8]: simulate(e,n)
	print("OPENJ_TESTS checks=",checks," failures=",failures)
	quit(1 if failures else 0)
func simulate(e: Dictionary,n: int) -> void:
	var g = Game.new()
	var ps = []
	for i in range(n): ps.append({"name":"P"+str(i),"key":KEY_1+i,"device":-1,"extra":0})
	g.start(e,ps)
	for r in range(2):
		for c in range(6):
			for row in range(5):
				check(g.select(c,row), "select")
				if g.s.state == "WAGER": check(g.wager(5), "DD wager")
				g.open_buzzers()
				if g.s.state == "BUZZ_OPEN": check(g.buzz((c+row)%n,100), "buzz")
				g.answer("What is " + g.s.clue.canonical_answer)
				check(g.s.state == "CLUE_RESOLUTION", "exact resolved")
				var saved = JSON.parse_string(JSON.stringify(g.s))
				g.s = saved
				var before = g.s.scores.duplicate()
				g.resolve(true)
				check(before == g.s.scores, "no duplicate scoring")
				g.next()
	check(g.s.used.size() == 60, "60 clues")
	check(g.s.state == "FINAL_WAGER", "final reached")
	while g.s.state == "FINAL_WAGER": check(g.final_wager(0), "final wager")
	while g.s.state == "FINAL_RESPONSE": g.final_answer("What is Kelvin?")
	while g.s.state == "FINAL_REVEAL": g.final_reveal(true)
	check(g.s.state == "RESULTS", "match complete "+str(n))
	g.start(e,ps)
	g.select(0,0)
	check(not g.buzz(0,1), "early rejected")
	g.open_buzzers()
	check(not g.buzz(0,2), "early locked")
	g.expire_buzz()
	g.next()
	g.select(0,1)
	g.open_buzzers()
	g.buzz(0,3)
	g.answer("almost")
	check(g.s.state == "ARBITRATION", "nonexact votes")
	check(not g.vote(0,true), "respondent excluded")
	g.s.match.confidence = 0.999
	check(g.s.state == "ARBITRATION", "near match review")
	g.s.match.confidence = 0.949
	g.finish_vote()
