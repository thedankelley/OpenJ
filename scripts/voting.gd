extends RefCounted
static func outcome(votes: Dictionary, confidence: float) -> Dictionary:
	var yes = 0
	var no = 0
	for vote in votes.values():
		if vote: yes += 1
		else: no += 1
	return {"accepted": yes > no or (yes == no and confidence > 0.80), "accept": yes, "reject": no, "fallback": yes == no, "no_votes": votes.is_empty()}
