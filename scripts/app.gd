extends Control
const Game = preload("res://scripts/game.gd")
const Save = preload("res://scripts/save_manager.gd")
const Packs = preload("res://scripts/pack_loader.gd")
const Matcher = preload("res://scripts/answer_matcher.gd")
const Vote = preload("res://scripts/voting.gd")
var game = Game.new()
var page: VBoxContainer
var body: VBoxContainer
var timer_label: Label
var entry: LineEdit
var remaining = 0.0
var screen = "MENU"
var players: Array = []
var collection: Dictionary
var episode_index = 0
var settings: Dictionary = {"reading": 6.0, "answer": 5.0, "vote": 15.0, "final": 30.0, "manual": false, "strict": false, "large": false, "mute": false, "privacy": true}
var colors = ["#e9bc63", "#67c7d0", "#ee8c9e", "#a3cd74", "#bc9bea", "#f29f68", "#8bafe9", "#e3d8b8"]
var symbols = ["●", "◆", "▲", "■", "★", "⬟", "＋", "✦"]
var status = ""
var binding_player = -1
var lobby_rows: Array = []
var draft: Dictionary = {}
var editor_text: TextEdit
var final_votes: Dictionary = {}
var final_match: Dictionary = {}
var final_ready = false
var test_label: Label

func _ready() -> void:
	settings.merge(Save.read("settings.json"), true)
	players = Save.read("players.json", [])
	collection = Packs.catalog()[0]
	var theme = Theme.new()
	theme.default_font_size = 22 if settings.large else 18
	for type in ["Button", "LineEdit", "TextEdit", "SpinBox", "OptionButton"]:
		var box = StyleBoxFlat.new()
		box.bg_color = Color("571a32")
		box.border_color = Color("947141")
		box.set_border_width_all(1)
		box.set_corner_radius_all(8)
		box.content_margin_left = 14
		box.content_margin_right = 14
		box.content_margin_top = 9
		box.content_margin_bottom = 9
		theme.set_stylebox("normal", type, box)
		var hover = box.duplicate()
		hover.bg_color = Color("80334e")
		theme.set_stylebox("hover", type, hover)
		theme.set_stylebox("focus", type, hover)
		theme.set_color("font_color", type, Color("fff0ca"))
	self.theme = theme
	Input.joy_connection_changed.connect(func(_device, _connected):
		status = "Controller connection changed. Keyboard fallback remains available."
		if screen == "LOBBY": lobby())
	menu()
	if "--ui-test" in OS.get_cmdline_user_args():
		await preload("res://scripts/self_test.gd").run(self)
		return
	if "--smoke" in OS.get_cmdline_user_args():
		players = default_players(3)
		start_game()
		await get_tree().create_timer(3.0).timeout
		get_viewport().get_texture().get_image().save_png("/tmp/openj-smoke.png")
		print("OPENJ_LAUNCH_OK ", DisplayServer.get_name(), " fps=", Engine.get_frames_per_second())
		get_tree().quit()

func default_players(n: int) -> Array:
	var result = []
	for i in range(n): result.append({"name": "Player " + str(i + 1), "key": KEY_1 + i, "device": -1, "extra": 0.0})
	return result
func clear(title: String, subtitle: String = "") -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	entry = null
	timer_label = null
	var background = ColorRect.new()
	background.color = Color("190a12")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var margin = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]: margin.add_theme_constant_override("margin_" + side, 26)
	add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	margin.add_child(page)
	var top = HBoxContainer.new()
	page.add_child(top)
	var brand = Label.new()
	brand.text = "OpenJ!  /  " + title
	brand.add_theme_font_size_override("font_size", 32)
	brand.add_theme_color_override("font_color", Color("e9bc63"))
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(brand)
	if screen == "GAME": button("Pause · Esc", pause_game, top)
	if not subtitle.is_empty(): label(subtitle, page, 17)
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	scroll.add_child(body)
func label(text: String, parent: Node = null, size: int = 22) -> Label:
	var l = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size + (4 if settings.large else 0))
	l.add_theme_color_override("font_color", Color("f6e7c6"))
	(parent if parent else body).add_child(l)
	return l
func button(text: String, callback: Callable, parent: Node = null) -> Button:
	var b = Button.new()
	b.text = text
	b.custom_minimum_size.y = 44
	b.pressed.connect(callback)
	(parent if parent else body).add_child(b)
	return b
func field(text: String = "", secret: bool = false) -> LineEdit:
	var e = LineEdit.new()
	e.text = text
	e.secret = secret
	e.custom_minimum_size.y = 48
	body.add_child(e)
	return e
func menu() -> void:
	screen = "MENU"
	clear("A little knowledge. A lively room.", "LOCAL QUIZ STUDIO  •  1–8 CONTESTANTS  •  ORIGINAL TRIVIA")
	label("THE BOARD IS YOURS.", null, 56)
	label("Two rounds. Sixty clues. One final wager.\nGather your players and make every response a question.", null, 26)
	button("Play →", lobby)
	if not Save.read("current.json").is_empty(): button("Resume saved match", resume_game)
	button("Collections & authoring", collections)
	button("Settings & accessibility", settings_page)
	button("Quit", func(): get_tree().quit())
	label("0.1 alpha · Offline · No accounts · Speech unavailable; keyboard response entry", null, 16)
	focus_first()
func focus_first() -> void:
	for c in body.get_children():
		if c is Button:
			c.grab_focus()
			break
func lobby() -> void:
	screen = "LOBBY"
	binding_player = -1
	if players.is_empty(): players = default_players(3)
	clear("Contestant lobby", "Keys 1–8 buzz by default. Remap: press a key or controller south button. Shared keyboard is required for answers.")
	var bar = HBoxContainer.new()
	body.add_child(bar)
	button("− Player", func():
		if players.size() > 1: players.pop_back()
		lobby(), bar)
	button("+ Player", func():
		if players.size() < 8: players.append(default_players(8)[players.size()])
		lobby(), bar)
	label(str(players.size()) + " contestants · " + ("Practice" if players.size() == 1 else ("Classic layout" if players.size() <= 3 else "Expanded layout")), bar)
	lobby_rows.clear()
	for i in range(players.size()):
		var row = HBoxContainer.new()
		body.add_child(row)
		var symbol = label(symbols[i], row, 28)
		symbol.modulate = Color(colors[i])
		var name_field = LineEdit.new()
		name_field.text = players[i].name
		name_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_field.text_changed.connect(func(t): players[i].name = t.left(30))
		row.add_child(name_field)
		var binding = OS.get_keycode_string(int(players[i].key))
		if players[i].device >= 0: binding += " / Pad " + str(players[i].device) + (" connected" if players[i].device in Input.get_connected_joypads() else " disconnected")
		button("Bind: " + binding, func():
			binding_player = i
			test_label.text = "Press the new buzzer for " + players[i].name, row)
		var extra = SpinBox.new()
		extra.max_value = 120
		extra.step = 5
		extra.value = players[i].extra
		extra.suffix = "s extra"
		extra.value_changed.connect(func(v): players[i].extra = v)
		row.add_child(extra)
	test_label = label(status if not status.is_empty() else "Press any assigned buzzer to test. Connected pads: " + str(Input.get_connected_joypads()), null, 18)
	label("Collection: " + str(collection.title))
	var episode_picker = OptionButton.new()
	for name in collection.episodes: episode_picker.add_item(str(name).get_file())
	episode_picker.selected = mini(episode_index, collection.episodes.size()-1)
	episode_picker.item_selected.connect(func(i): episode_index = i)
	body.add_child(episode_picker)
	button("Choose collection", collections)
	button("Start match →", start_game)
	button("Main menu", menu)
func start_game() -> void:
	Save.write("players.json", players)
	var episode = Packs.load_episode(collection, episode_index)
	if episode.is_empty():
		status = "Cannot load selected episode."
		collections()
		return
	game.start(episode, players.duplicate(true), int(Time.get_unix_time_from_system()))
	show_game()
func resume_game() -> void:
	game.s = Save.read("current.json")
	if game.s.get("schema") != 1 or not game.s.has("episode"):
		menu()
		return
	players = game.s.players
	if game.s.state == "PAUSED": game.s.state = game.s.previous_state
	show_game(true)
func persist() -> void:
	if not game.s.is_empty():
		game.s.remaining = remaining
		if not Save.write("current.json", game.s): status = "Save failed; check data directory permissions."
func show_game(resuming: bool = false) -> void:
	screen = "GAME"
	var s = game.s
	clear("Round " + str(s.round + 1) + "  ·  " + s.state.replace("_", " "), "Selector: " + s.players[s.selector].name + "  •  " + ("PRACTICE / self-judge available" if s.players.size() == 1 else "Visible peer voting; exact answers accepted automatically"))
	remaining = float(s.get("remaining", 0)) if resuming else 0.0
	match s.state:
		"BOARD_SELECT": board()
		"WAGER":
			label("DAILY DOUBLE", null, 48)
			label(s.players[s.selector].name + " alone answers. Category: " + s.category)
			wager_ui(false)
		"CLUE_READING", "BUZZ_OPEN", "ANSWER_ENTRY", "ARBITRATION", "CLUE_RESOLUTION": clue_ui(resuming)
		"FINAL_WAGER": final_wager_ui()
		"FINAL_RESPONSE": final_response_ui(resuming)
		"FINAL_REVEAL": final_reveal_ui()
		"RESULTS": results()
	scoreboard()
	persist()
func scoreboard() -> void:
	var studio = preload("res://scripts/studio.gd").new()
	studio.contestant_count = players.size()
	page.add_child(studio)
	var grid = GridContainer.new()
	grid.columns = mini(4 if players.size() > 4 else players.size(), 4)
	page.add_child(grid)
	for i in range(players.size()):
		var panel = PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var box = StyleBoxFlat.new()
		box.bg_color = Color("401427")
		box.border_color = Color(colors[i])
		box.border_width_top = 4
		box.content_margin_left = 14
		box.content_margin_top = 8
		box.content_margin_bottom = 8
		panel.add_theme_stylebox_override("panel", box)
		grid.add_child(panel)
		var l = Label.new()
		l.text = symbols[i] + " " + str(players[i].name) + "   $" + str(int(game.s.scores[i]))
		l.add_theme_color_override("font_color", Color(colors[i]))
		panel.add_child(l)
func board() -> void:
	var cats = game.s.episode.rounds[game.s.round].categories
	var custom = cats.size() != 6
	for c in cats:
		if c.clues.size() != 5: custom = true
	if custom: label("CUSTOM / PRACTICE BOARD • This pack is not a standard 6 × 5 round", null, 16)
	var grid = GridContainer.new()
	grid.columns = cats.size()
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)
	for cat in cats:
		var l = label(cat.name, grid, 20)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(175, 65)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for row in range(5):
		for col in range(cats.size()):
			var b = button("", func():
				if game.select(col, row): show_game(), grid)
			b.custom_minimum_size = Vector2(175, 62)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.add_theme_font_size_override("font_size", 30)
			if row >= cats[col].clues.size(): b.disabled = true
			else:
				var q = cats[col].clues[row]
				b.disabled = q.id in game.s.used
				b.text = "—" if b.disabled else "$" + str(int(q.value))
func clock_label(seconds: float, resuming: bool = false) -> void:
	if not resuming: remaining = seconds
	timer_label = label("", null, 22)
func clue_ui(resuming: bool) -> void:
	var s = game.s
	label(s.category + "  /  $" + str(s.wager), null, 20)
	label(s.clue.clue, null, 38)
	match s.state:
		"CLUE_READING":
			label("READING • Early buzzes lock out that contestant for this clue.")
			if not settings.manual: clock_label(settings.reading, resuming)
			button("Host: finish reading / open buzzers", func(): game.open_buzzers(); show_game())
		"BUZZ_OPEN":
			label("BUZZ NOW", null, 44)
			label("Locked out: " + str(s.locked) + "  •  Already attempted: " + str(s.attempted), null, 16)
			clock_label(10, resuming)
			for i in range(players.size()):
				if not i in s.locked and not i in s.attempted:
					button(symbols[i] + " " + players[i].name + " — buzz", func():
						if game.buzz(i, Time.get_ticks_usec()): show_game())
		"ANSWER_ENTRY":
			label(players[s.respondent].name + " has the floor", null, 28)
			label("Type a response; buzzer keys are ignored while typing. Hidden text is a shared-screen courtesy, not secure privacy.", null, 16)
			entry = field("", settings.privacy)
			entry.placeholder_text = "What is…"
			entry.text_submitted.connect(submit_answer)
			clock_label(settings.answer + players[s.respondent].extra, resuming)
			button("Submit response", func(): submit_answer(entry.text))
			button("Reveal / hide typing", func(): entry.secret = not entry.secret)
			label("Microphone unavailable: this alpha has no native speech bridge. No audio is recorded.", null, 15)
			entry.grab_focus()
		"ARBITRATION":
			label("Submitted: “" + s.answer + "”", null, 30)
			label("Confidence: %.3f · %s" % [s.match.confidence, s.match.reason], null, 16)
			label("Judge factual correctness. Respondent cannot vote. Press your buzzer to ACCEPT; hold Shift + buzzer to REJECT. Pad south accepts / east rejects.", null, 18)
			clock_label(settings.vote, resuming)
			if players.size() == 1:
				button("Practice self-judge: ACCEPT", func(): game.event("practice_override", {"accepted": true}); game.resolve(true); show_game())
				button("Practice self-judge: REJECT", func(): game.event("practice_override", {"accepted": false}); game.resolve(false); show_game())
			for i in range(players.size()):
				if i == int(s.respondent): continue
				var row = HBoxContainer.new()
				body.add_child(row)
				var cast = s.votes.has(str(i))
				label(symbols[i] + " " + players[i].name + ("  ● " + ("ACCEPT" if s.votes[str(i)] else "REJECT") if cast else "  ○ waiting"), row)
				if not cast:
					button("ACCEPT", func(): cast_vote(i, true), row)
					button("REJECT", func(): cast_vote(i, false), row)
			button("Finalize votes / abstentions", finish_vote)
		"CLUE_RESOLUTION":
			label("Answer: " + s.clue.canonical_answer, null, 32)
			label("Correct response awarded." if s.get("correct", false) else "Clue closed.")
			if s.has("match") and not s.match.exact:
				var outcome = Vote.outcome(s.votes, s.match.confidence)
				label(("No votes; confidence fallback" if outcome.no_votes else "Votes: %d accept / %d reject" % [outcome.accept, outcome.reject]) + " · Ties require confidence strictly > 0.80", null, 16)
			button("Continue →", func(): game.next(); show_game())
func submit_answer(text: String) -> void:
	game.answer(text, settings.strict)
	show_game()
func cast_vote(i: int, yes: bool) -> void:
	if game.vote(i, yes):
		game.s.remaining = remaining
		show_game(true)
func finish_vote() -> void:
	game.finish_vote()
	show_game()
func wager_ui(final: bool) -> void:
	var p = game.s.eligible[game.s.final_cursor] if final else game.s.selector
	var maximum = maxi(0, game.s.scores[p]) if final else maxi(game.s.scores[p], 1000 * (game.s.round + 1))
	label("Wager range: " + ("0" if final else "5") + "–" + str(maximum))
	entry = field("0" if final else "5", final)
	var submit = func(_text = ""):
		if not entry.text.is_valid_int(): return
		var success = game.final_wager(int(entry.text)) if final else game.wager(int(entry.text))
		if success: show_game()
	entry.text_submitted.connect(submit)
	button("Lock wager", submit)
	entry.grab_focus()
func final_wager_ui() -> void:
	label("FINAL  /  " + game.s.episode.final.category, null, 40)
	label(players[game.s.eligible[game.s.final_cursor]].name + ": take the keyboard. Others, please look away.")
	wager_ui(true)
func final_response_ui(resuming: bool) -> void:
	label("FINAL  /  " + game.s.episode.final.category, null, 28)
	label(game.s.episode.final.clue, null, 36)
	var p = game.s.eligible[game.s.final_cursor]
	label(players[p].name + ": private response. Question form required.")
	label("Alpha uses sequential shared-keyboard turns; each contestant receives a full response window.", null, 16)
	entry = field("", true)
	var submit = func(_text = ""): game.final_answer(entry.text); show_game()
	entry.text_submitted.connect(submit)
	button("Lock response", submit)
	clock_label(settings.final + players[p].extra, resuming)
	entry.grab_focus()
func final_reveal_ui() -> void:
	var s = game.s
	var p = s.eligible[s.final_cursor]
	var answer = s.final_answers[str(p)]
	final_match = Matcher.match_answer(answer, s.episode.final, true)
	final_votes = s.get("final_votes_current", {})
	label(players[p].name + "  /  Wager $" + str(s.final_wagers[str(p)]), null, 32)
	label("Response: “" + answer + "”", null, 32)
	if final_match.exact:
		label("Exact answer accepted.")
		button("Apply score & next →", func(): finish_final(true))
	else:
		label("Peer review · confidence %.3f · %s" % [final_match.confidence, final_match.reason])
		for i in range(players.size()):
			if i == int(p): continue
			var row = HBoxContainer.new()
			body.add_child(row)
			label(players[i].name + (" · " + ("ACCEPT" if final_votes[str(i)] else "REJECT") if final_votes.has(str(i)) else " · waiting"), row)
			if not final_votes.has(str(i)):
				button("Accept", func(): final_cast(i, true), row)
				button("Reject", func(): final_cast(i, false), row)
		if players.size() == 1:
			button("Practice: accept", func(): finish_final(true))
			button("Practice: reject", func(): finish_final(false))
		button("Finalize review", func(): finish_final(Vote.outcome(final_votes, final_match.confidence).accepted))
func final_cast(i: int, yes: bool) -> void:
	if i == int(game.s.eligible[game.s.final_cursor]) or final_votes.has(str(i)): return
	final_votes[str(i)] = yes
	game.s.final_votes_current = final_votes
	game.event("final_vote", {"player": i, "accept": yes})
	show_game()
func finish_final(yes: bool) -> void:
	game.s.final_votes_current = {}
	game.final_reveal(yes)
	show_game()
func results() -> void:
	var high = game.s.scores.max()
	var winners = []
	for i in range(players.size()):
		if game.s.scores[i] == high: winners.append(players[i].name)
	label("VICTORY  /  " + " & ".join(winners), null, 46)
	label("Final answer: " + game.s.episode.final.canonical_answer)
	label("Ties share victory. Match audit is saved locally.")
	Save.write("last_result.json", game.s)
	button("Rematch", start_game)
	button("Main menu", menu)
func pause_game() -> void:
	if screen != "GAME": return
	game.s.previous_state = game.s.state
	game.s.state = "PAUSED"
	persist()
	screen = "PAUSED"
	clear("Paused", "Timers are stopped. Progress is saved.")
	button("Resume", func(): game.s.state = game.s.previous_state; show_game(true))
	button("Add 15 seconds & resume", func(): game.s.remaining += 15; game.event("time_extension", {"seconds": 15}); game.s.state = game.s.previous_state; show_game(true))
	button("Save & main menu", menu)
func _process(delta: float) -> void:
	if screen != "GAME" or remaining <= 0: return
	remaining = maxf(0, remaining - delta)
	if is_instance_valid(timer_label): timer_label.text = "TIME  %.1f s" % remaining
	if remaining == 0:
		match game.s.state:
			"CLUE_READING": game.open_buzzers(); show_game()
			"BUZZ_OPEN": game.expire_buzz(); show_game()
			"ANSWER_ENTRY": game.answer("", settings.strict); game.resolve(false); show_game()
			"ARBITRATION": finish_vote()
			"FINAL_RESPONSE": game.final_answer(entry.text); show_game()
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if screen == "GAME": pause_game(); get_viewport().set_input_as_handled(); return
		elif screen == "PAUSED": game.s.state = game.s.previous_state; show_game(true); return
	var pressed = (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventJoypadButton and event.pressed)
	if not pressed: return
	if screen == "LOBBY" and binding_player >= 0:
		for i in range(players.size()):
			if i == binding_player: continue
			if (event is InputEventKey and players[i].key == event.physical_keycode) or (event is InputEventJoypadButton and players[i].device == event.device):
				test_label.text = "Binding collision. Choose a different buzzer."
				return
		if event is InputEventKey:
			if event.physical_keycode in [KEY_ESCAPE, KEY_ENTER, KEY_TAB, KEY_SHIFT, KEY_CTRL, KEY_ALT]:
				test_label.text = "That key is reserved for navigation or voting."
				return
			players[binding_player].key = event.physical_keycode
		elif event.button_index == JOY_BUTTON_A: players[binding_player].device = event.device
		else: return
		lobby()
		get_viewport().set_input_as_handled()
		return
	if screen == "LOBBY" and get_viewport().gui_get_focus_owner() is LineEdit: return
	if screen == "GAME" and game.s.state in ["ANSWER_ENTRY", "FINAL_RESPONSE", "WAGER", "FINAL_WAGER"]: return
	for i in range(players.size()):
		var hit = event is InputEventKey and event.physical_keycode == int(players[i].key)
		var reject = event is InputEventKey and event.shift_pressed
		if event is InputEventJoypadButton and event.device == int(players[i].device):
			hit = event.button_index in [JOY_BUTTON_A, JOY_BUTTON_B]
			reject = event.button_index == JOY_BUTTON_B
		if not hit: continue
		if screen == "LOBBY": test_label.text = symbols[i] + " " + players[i].name + " — BUZZER WORKS"
		elif screen == "GAME":
			if game.s.state == "ARBITRATION": cast_vote(i, not reject)
			elif game.s.state == "FINAL_REVEAL" and not final_match.get("exact", false): final_cast(i, not reject)
			elif game.buzz(i, Time.get_ticks_usec()): show_game()
			else: persist()
		get_viewport().set_input_as_handled()
func settings_page() -> void:
	screen = "SETTINGS"
	clear("Settings & accessibility")
	for pair in [["reading", "Reading interval", 1, 60], ["answer", "Answer seconds", 5, 120], ["vote", "Voting seconds", 5, 120], ["final", "Final seconds per contestant", 30, 180]]:
		var row = HBoxContainer.new()
		body.add_child(row)
		label(pair[1], row)
		var spin = SpinBox.new()
		spin.min_value = pair[2]
		spin.max_value = pair[3]
		spin.value = settings[pair[0]]
		spin.value_changed.connect(func(v): settings[pair[0]] = v; Save.write("settings.json", settings))
		row.add_child(spin)
	for pair in [["manual", "Host opens buzzers manually"], ["strict", "Require question form in regular rounds"], ["privacy", "Hide typed answers by default"], ["large", "Larger text (restart to apply theme)"]]:
		var check = CheckButton.new()
		check.text = pair[1]
		check.button_pressed = settings[pair[0]]
		check.toggled.connect(func(v): settings[pair[0]] = v; Save.write("settings.json", settings))
		body.add_child(check)
	label("Adjudication policy: only exact canonical / alias matches auto-win. All other confidence scores require review. Ties and abstentions accept strictly above 0.80. Votes cannot be revised.", null, 18)
	label("No animations or audio in this build. Speech input unavailable. Per-player time accommodation is set in the lobby. Esc pauses and offers a logged time extension.", null, 18)
	button("Toggle fullscreen", func(): DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN))
	button("Clear saved match & history…", func(): confirm("Delete current match and last result?", func(): Save.write("current.json", {}); Save.write("last_result.json", {})))
	button("Back", menu)
func confirm(text: String, callback: Callable) -> void:
	var dialog = ConfirmationDialog.new()
	dialog.dialog_text = text
	add_child(dialog)
	dialog.confirmed.connect(callback)
	dialog.popup_centered()
func collections() -> void:
	screen = "COLLECTIONS"
	clear("Collections", "Local JSON & .openjpack imports. No download service. Select an episode in the lobby.")
	if not status.is_empty(): label(status, null, 18)
	var search = field()
	search.placeholder_text = "Search collections"
	var sort = OptionButton.new()
	sort.add_item("Title A–Z")
	sort.add_item("Title Z–A")
	body.add_child(sort)
	var list = VBoxContainer.new()
	body.add_child(list)
	var refresh = func(_arg = null):
		for child in list.get_children(): child.queue_free()
		var all = Packs.catalog()
		all.sort_custom(func(a,b): return str(a.get("title", "")) < str(b.get("title", "")) if sort.selected == 0 else str(a.get("title", "")) > str(b.get("title", "")))
		for item in all:
			if not search.text.to_lower() in str(item.get("title", "")).to_lower(): continue
			var row = VBoxContainer.new()
			list.add_child(row)
			label(str(item.get("title", "Untitled")) + "  ·  " + str(item.episodes.size()) + " episode(s)", row, 24)
			label(str(item.get("author", "Unknown author")) + " · " + str(item.get("language", "unspecified language")) + " · " + str(item.get("description", "")), row, 16)
			var bar = HBoxContainer.new()
			row.add_child(bar)
			if item.get("enabled", true): button("Select", func(): collection = item; episode_index = 0; lobby(), bar)
			button("Edit copy", func(): draft = Packs.load_episode(item); author(), bar)
			if not str(item.path).begins_with("res://"):
				button("Disable" if item.get("enabled", true) else "Enable", func():
					var index = Save.read("collections.json", [])
					for x in index:
						if x.path == item.path: x.enabled = not x.get("enabled", true)
					Save.write("collections.json", index)
					collections(), bar)
				button("Delete…", func(): confirm("Delete imported collection and its files?", func(): delete_collection(item)), bar)
	search.text_changed.connect(refresh)
	sort.item_selected.connect(refresh)
	refresh.call()
	button("Import JSON / .openjpack…", func(): file_dialog(false, func(path): status = Packs.import_pack(path); collections()))
	button("Author new pack from starter", func(): draft = Packs.load_episode(Packs.catalog()[0]); draft.title = "My original collection"; author())
	button("Main menu", menu)
func delete_collection(item: Dictionary) -> void:
	var index = Save.read("collections.json", [])
	index = index.filter(func(x): return x.path != item.path)
	Save.write("collections.json", index)
	# Only delete indexed files under the application's own collections directory.
	var base = Save.root().path_join("collections") + "/"
	if str(item.path).begins_with(base):
		for name in item.episodes:
			if not ".." in name: DirAccess.remove_absolute(item.path.path_join(name))
		DirAccess.remove_absolute(item.path.path_join("manifest.json"))
		DirAccess.remove_absolute(item.path.path_join("LICENSE.txt"))
		DirAccess.remove_absolute(item.path.path_join("episodes"))
		DirAccess.remove_absolute(item.path)
	if collection.path == item.path: collection = Packs.catalog()[0]; episode_index = 0
	collections()
func file_dialog(save: bool, callback: Callable) -> void:
	var d = FileDialog.new()
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.file_mode = FileDialog.FILE_MODE_SAVE_FILE if save else FileDialog.FILE_MODE_OPEN_FILE
	d.filters = PackedStringArray(["*.openjpack ; OpenJ pack", "*.json ; JSON", "*.zip ; ZIP"])
	d.use_native_dialog = true
	d.file_selected.connect(callback)
	add_child(d)
	if save: d.current_file = "my_collection.openjpack"
	d.popup_centered_ratio(0.8)
func author() -> void:
	screen = "AUTHOR"
	clear("Pack workshop", "Edit a clue with the form, or edit the complete episode JSON below. Export validates all fields. Starter content is CC0.")
	var title_edit = field(str(draft.get("title", "Untitled")))
	title_edit.text_changed.connect(func(t): draft.title = t)
	var round_pick = OptionButton.new()
	round_pick.add_item("Round 1")
	round_pick.add_item("Round 2")
	body.add_child(round_pick)
	var cat_pick = OptionButton.new()
	body.add_child(cat_pick)
	var clue_pick = OptionButton.new()
	body.add_child(clue_pick)
	var category_name = field()
	var clue_text = field()
	var answer_text = field()
	var alias_text = field()
	var value_text = field()
	category_name.placeholder_text = "Category name"
	clue_text.placeholder_text = "Clue statement"
	answer_text.placeholder_text = "Canonical answer"
	alias_text.placeholder_text = "Accepted aliases separated by |"
	value_text.placeholder_text = "Clue value"
	var load_clue = func(_arg = null):
		var c = draft.rounds[round_pick.selected].categories[cat_pick.selected]
		var q = c.clues[clue_pick.selected]
		category_name.text = c.name
		clue_text.text = q.clue
		answer_text.text = q.canonical_answer
		alias_text.text = "|".join(q.get("accepted_variants", []))
		value_text.text = str(int(q.value))
	var load_category = func(_arg = null):
		clue_pick.clear()
		for q in draft.rounds[round_pick.selected].categories[cat_pick.selected].clues: clue_pick.add_item(q.id)
		load_clue.call()
	var load_round = func(_arg = null):
		cat_pick.clear()
		for c in draft.rounds[round_pick.selected].categories: cat_pick.add_item(c.name)
		load_category.call()
	round_pick.item_selected.connect(load_round)
	cat_pick.item_selected.connect(load_category)
	clue_pick.item_selected.connect(load_clue)
	load_round.call()
	button("Apply clue form to draft", func():
		var c = draft.rounds[round_pick.selected].categories[cat_pick.selected]
		var q = c.clues[clue_pick.selected]
		c.name = category_name.text
		q.clue = clue_text.text
		q.canonical_answer = answer_text.text
		q.accepted_variants = Array(alias_text.text.split("|", false))
		q.value = int(value_text.text)
		editor_text.text = JSON.stringify(draft, "\t"))
	label("Complete episode JSON · Add/remove categories and clues here; stable unique IDs required.", null, 16)
	editor_text = TextEdit.new()
	editor_text.text = JSON.stringify(draft, "\t")
	editor_text.custom_minimum_size.y = 320
	body.add_child(editor_text)
	var report = label("", null, 16)
	button("Validate & export .openjpack…", func():
		var parsed = JSON.parse_string(editor_text.text)
		var errors = preload("res://scripts/pack_validator.gd").episode(parsed)
		if not errors.is_empty(): report.text = "; ".join(errors); return
		draft = parsed
		file_dialog(true, func(path): report.text = Packs.export_episode(draft, path)))
	button("Back to collections", collections)
