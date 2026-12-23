extends RefCounted
## What the table says about pairs: which team goes first and the words for the end of a hand. Pure: the points
## and the way of going out come from the server.

const KNOCKS := {"carroca": " de carroça", "la_e_lo": " lá e lô", "cruzada": " cruzada"}


## Teams with the bottom seat's one first, and that seat first inside it.
static func teams_in_order(teams: Array, bottom_seat: int) -> Array:
	var ordered: Array = []
	for team: Dictionary in teams:
		var seats: Array = team["seats"].duplicate()
		var at := seats.find(bottom_seat)
		if at < 0:
			ordered.append({"seats": seats, "score": team["score"]})
		else:
			seats = seats.slice(at) + seats.slice(0, at)
			ordered.push_front({"seats": seats, "score": team["score"]})
	return ordered


## who is whoever went out; ignored when the table is blocked.
static func headline(reason: String, knock: String, who: String) -> String:
	if reason == "blocked":
		return "Jogo travado"
	return "%s bateu%s" % [who, KNOCKS.get(knock, "")]


static func award(points: int, team: String) -> String:
	if points <= 0 or team.is_empty():
		return "Empate: ninguém pontua"
	return "+%d para %s" % [points, team]
