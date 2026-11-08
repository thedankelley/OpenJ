extends RefCounted
static func episode(e: Variant) -> Array:
	var errors = []
	if not e is Dictionary: return ["Episode must be an object"]
	if not e.get("rounds") is Array or e.rounds.size() != 2: return ["Alpha requires two rounds (custom sizes allowed)"]
	var ids = {}
	for r in range(2):
		if not e.rounds[r] is Dictionary or not e.rounds[r].get("categories") is Array: return ["Round categories missing"]
		if e.rounds[r].categories.is_empty() or e.rounds[r].categories.size() > 6: return ["Use 1–6 categories"]
		for c in e.rounds[r].categories:
			if not c is Dictionary or not c.get("clues") is Array or not c.get("name") is String: return ["Category name/clues missing"]
			if c.clues.is_empty() or c.clues.size() > 5: return ["Use 1–5 clues per category"]
			for q in c.clues:
				if not q is Dictionary: return ["Clue must be an object"]
				for key in ["id", "clue", "canonical_answer"]:
					if not q.get(key) is String or q[key].strip_edges().is_empty() or q[key].length() > 4000: errors.append("Missing/oversized " + key)
				if ids.has(q.get("id", "")): errors.append("Duplicate clue ID")
				ids[q.get("id", "")] = true
				if not q.get("value") is float and not q.get("value") is int: errors.append("Value must be numeric")
				elif q.value <= 0 or q.value > 100000 or q.value != floor(q.value): errors.append("Invalid value")
				if q.has("regex"): errors.append("Regex answers are unsupported in alpha; use aliases")
				for field in ["accepted_variants", "required_terms", "forbidden_terms"]:
					if q.has(field):
						if not q[field] is Array: errors.append("Expected array: " + field)
						else:
							for item in q[field]:
								if not item is String: errors.append("Expected string: " + field)
	if not e.get("final") is Dictionary: errors.append("Final missing")
	else:
		for field in ["category", "clue", "canonical_answer"]:
			if not e.final.get(field) is String or e.final[field].is_empty(): errors.append("Final " + field + " missing")
	return errors
