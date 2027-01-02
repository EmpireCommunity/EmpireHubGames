extends SceneTree
## Testes headless do template mínimo de Jogo da Velha.

const Messages := preload("res://bridge/messages.gd")
const Model := preload("res://model.gd")
const Scene := preload("res://velha.tscn")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var failed := false

	# Mensagem malformada deve virar dicionário vazio
	if not Messages.parse("nao eh json").is_empty():
		print("FAIL: JSON inválido foi aceito")
		failed = true
	if not Messages.parse('{"v":2,"type":"load","gameId":"velha","mode":"classico"}').is_empty():
		print("FAIL: versão errada foi aceita")
		failed = true

	# Leitura válida de view e legal
	var parsed := Model.parse_view({
		"mode": "classico",
		"board": [0, null, 1, null, null, null, null, null, null],
		"marks": [{"seat": 0, "mark": "X"}, {"seat": 1, "mark": "O"}],
		"turn": 0,
		"lastMove": 2,
		"winLine": null,
	})
	if parsed.is_empty() or parsed["board"][0] != 0 or parsed["board"][1] != -1:
		print("FAIL: parse_view incorreto")
		failed = true

	if not Model.parse_view({"board": [0, 1]}).is_empty():
		print("FAIL: view curta foi aceita")
		failed = true

	var legal := Model.parse_legal({"view": null, "legal": [1, 3, 4]})
	if legal.size() != 3:
		print("FAIL: parse_legal incorreto")
		failed = true

	# Instancia a cena e aplica um update inteiro
	var node := Scene.instantiate()
	root.add_child(node)
	await process_frame
	node._on_message({
		"type": "table",
		"yourSeat": 0,
		"seats": [
			{"seat": 0, "name": "Ana", "connected": true},
			{"seat": 1, "name": "Beto", "connected": true},
		],
		"turnSeats": [0],
	})
	node._on_message({
		"type": "update",
		"seq": 1,
		"view": {
			"mode": "classico",
			"board": [0, null, null, null, 1, null, null, null, null],
			"marks": [{"seat": 0, "mark": "X"}, {"seat": 1, "mark": "O"}],
			"turn": 0,
			"lastMove": 4,
			"winLine": null,
		},
		"events": [],
		"secret": {"view": null, "legal": [1, 2, 3, 5, 6, 7, 8]},
		"animate": false,
	})
	if not node._can_act() or node._seq != 1:
		print("FAIL: cena não ficou pronta para jogar")
		failed = true
	node.queue_free()

	if failed:
		quit(1)
		return
	print("OK")
	quit(0)
