extends RefCounted

static func normalize(s: String) -> String:
	s = s.to_lower().strip_edges()
	for prefix in ["what is ", "what are ", "who is ", "who are ", "where is ", "where are ", "when is ", "what was ", "who was ", "what's ", "who's "]:
		if s.begins_with(prefix):
			s = s.substr(prefix.length())
			break
	while not s.is_empty() and s.right(1) in ["?", ".", "!", ","]:
		s = s.left(-1)
	for article in ["the ", "an ", "a "]:
		if s.begins_with(article):
			s = s.substr(article.length())
			break
	return " ".join(s.split(" ", false))

static func question(s: String) -> bool:
	var first = s.to_lower().strip_edges().get_slice(" ", 0)
	return first in ["what", "who", "where", "when", "which", "what's", "who's"]

static func match_answer(s: String, clue: Dictionary, strict: bool = false) -> Dictionary:
	var a = normalize(s)
	var b = normalize(str(clue.canonical_answer))
	if strict and not question(s):
		return {"exact": false, "confidence": 0.0, "reason": "Question form required"}
	var aliases = [b]
	for alias in clue.get("accepted_variants", []):
		aliases.append(normalize(alias))
	if a in aliases:
		return {"exact": true, "confidence": 1.0, "reason": "Exact canonical answer or explicit alias"}
	var confidence = a.similarity(b)
	var numbers = RegEx.new()
	numbers.compile("[0-9]+")
	var na = []
	var nb = []
	for hit in numbers.search_all(a): na.append(hit.get_string())
	for hit in numbers.search_all(b): nb.append(hit.get_string())
	if na != nb or ("not" in a.split(" ")) != ("not" in b.split(" ")):
		confidence = minf(confidence, 0.4)
	if a.length() <= 4 or b.length() <= 4:
		confidence = minf(confidence, 0.8)
	for term in clue.get("required_terms", []):
		if not normalize(term) in a.split(" "): confidence = minf(confidence, 0.4)
	for term in clue.get("forbidden_terms", []):
		if normalize(term) in a.split(" "): confidence = 0.0
	return {"exact": false, "confidence": clampf(confidence, 0, 0.999), "reason": "Conservative character similarity; every non-exact answer goes to review"}
