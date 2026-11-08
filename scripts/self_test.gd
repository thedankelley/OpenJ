extends RefCounted
static func run(app: Control) -> void:
	var begin = Time.get_ticks_msec()
	var phases = {}
	app.settings.privacy = false
	for n in [1, 3, 8]:
		app.players = app.default_players(n)
		app.lobby()
		await app.get_tree().process_frame
		app.start_game()
		for r in range(2):
			for c in range(6):
				for row in range(5):
					app.game.select(c,row)
					app.show_game()
					phases[app.game.s.state] = true
					if app.game.s.state == "WAGER": app.game.wager(5)
					app.game.open_buzzers()
					if app.game.s.state == "BUZZ_OPEN": app.game.buzz((c+row)%n,Time.get_ticks_usec())
					app.show_game()
					phases[app.game.s.state] = true
					await app.get_tree().process_frame
					app.game.answer("What is " + app.game.s.clue.canonical_answer)
					app.show_game()
					app.game.next()
					app.show_game()
		while app.game.s.state == "FINAL_WAGER":
			phases["FINAL_WAGER"] = true
			app.game.final_wager(0)
			app.show_game()
		while app.game.s.state == "FINAL_RESPONSE":
			phases["FINAL_RESPONSE"] = true
			app.game.final_answer("What is Kelvin?")
			app.show_game()
		while app.game.s.state == "FINAL_REVEAL":
			phases["FINAL_REVEAL"] = true
			app.finish_final(true)
		assert(app.game.s.state == "RESULTS")
		print("UI_MATCH_COMPLETE players=",n," clues=",app.game.s.used.size())
		await app.get_tree().process_frame
	app.start_game()
	app.game.select(0,0)
	app.game.open_buzzers()
	app.game.buzz(0,1)
	app.game.answer("A near answer")
	app.show_game()
	app.cast_vote(1,true)
	app.cast_vote(2,false)
	await app.get_tree().process_frame
	app.get_viewport().get_texture().get_image().save_png("/tmp/openj-voting.png")
	app.pause_game()
	app.resume_game()
	assert(app.game.s.state == "ARBITRATION")
	app.finish_vote()
	app.collections()
	await app.get_tree().process_frame
	app.draft = app.Packs.load_episode(app.Packs.catalog()[0])
	app.author()
	await app.get_tree().process_frame
	app.settings_page()
	await app.get_tree().process_frame
	app.start_game()
	await app.get_tree().create_timer(3).timeout
	app.get_viewport().get_texture().get_image().save_png("/tmp/openj-eight.png")
	print("OPENJ_UI_TEST_OK phases=",phases.keys()," elapsed_ms=",Time.get_ticks_msec()-begin," fps=",Engine.get_frames_per_second()," static_memory=",OS.get_static_memory_usage())
	app.get_tree().quit()
