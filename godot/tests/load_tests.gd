extends RefCounted
## The loader: every game the hub can name opens, one table at a time.

const Main := preload("res://main.gd")


static func run(root: Node, check: Callable) -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for id: String in Main.SCENES:
		await main._load(id)
		check.call(main._game != null and main._game.scene_file_path == Main.SCENES[id], id + " opens")
	var last: Node = main._game
	await main._load("capote")
	check.call(main._game != last and main._game.scene_file_path == Main.SCENES["capote"], "another game takes its place")
	await main._load("nothing")
	check.call(main._game == null, "an unknown game leaves no table")
	# What arrives while a table opens reaches it, and a later load wins over one still waiting.
	main._load("truco")
	main._load("pool")
	main._on_message({"type": "result", "result": {"reason": "score", "seats": []}})
	check.call(main._held.size() == 1 or main._game != null, "a message for the opening table is kept")
	for i in 3:
		await root.get_tree().process_frame
	check.call(main._game != null and main._game.scene_file_path == Main.SCENES["pool"], "the last load wins")
	check.call(main._held.is_empty() and not main._sign.visible, "nothing stays held and the sign goes")
	main.queue_free()
