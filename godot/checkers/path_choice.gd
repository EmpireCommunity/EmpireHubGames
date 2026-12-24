extends RefCounted
## Choosing one of the offered paths square by square. Pure: it only narrows the server's list.
## A prefix is the start square followed by the squares chosen so far.


static func starts(paths: Array) -> Array:
	var found: Array = []
	for path: Array in paths:
		if not found.has(path[0]):
			found.append(path[0])
	return found


static func matching(paths: Array, prefix: Array) -> Array:
	var found: Array = []
	for path: Array in paths:
		if path.size() >= prefix.size() and path.slice(0, prefix.size()) == prefix and not found.has(path):
			found.append(path)
	return found


## Whether what is offered takes pieces, which the rules then make mandatory: some step jumps over an occupied square.
static func captures(paths: Array, board: String) -> bool:
	for path: Array in paths:
		for i in path.size() - 1:
			var from := Vector2i(path[i] % 8, path[i] / 8)
			var to := Vector2i(path[i + 1] % 8, path[i + 1] / 8)
			var step := (to - from).sign()
			var at := from + step
			while at != to and at.x >= 0 and at.x < 8 and at.y >= 0 and at.y < 8:
				if board[at.y * 8 + at.x] != ".":
					return true
				at += step
	return false


## {way, forks}: `way` is the run every remaining path shares, starting with the prefix; `forks` are the squares
## that tell them apart, empty when a single path is left.
static func options(paths: Array, prefix: Array) -> Dictionary:
	var left := matching(paths, prefix)
	if left.is_empty():
		return {"way": [], "forks": []}
	var way: Array = left[0]
	for path: Array in left:
		var same := 0
		while same < mini(way.size(), path.size()) and way[same] == path[same]:
			same += 1
		way = way.slice(0, same)
	var forks: Array = []
	for path: Array in left:
		if path.size() > way.size() and not forks.has(path[way.size()]):
			forks.append(path[way.size()])
	return {"way": way, "forks": forks}


## A tap on a square: {move: path} when it completes a path, {prefix} when it narrows the choice or lies on the
## way, {} when it means nothing here.
static func tap(paths: Array, prefix: Array, square: int) -> Dictionary:
	var offered := options(paths, prefix)
	var way: Array = offered["way"]
	if way.is_empty():
		return {}
	if offered["forks"].is_empty() and square == way[-1]:
		return {"move": way}
	if offered["forks"].has(square):
		var narrowed: Array = way + [square]
		var left := matching(paths, narrowed)
		if left.size() == 1 and left[0].size() == narrowed.size():
			return {"move": left[0]}
		return {"prefix": narrowed}
	if way.slice(prefix.size()).has(square):
		return {"prefix": prefix}
	return {}


## A piece dropped on a square also plays the only path that ends there.
static func drop(paths: Array, prefix: Array, square: int) -> Dictionary:
	var ending := matching(paths, prefix).filter(func(path: Array) -> bool: return path[-1] == square)
	if ending.size() == 1:
		return {"move": ending[0]}
	return tap(paths, prefix, square)
