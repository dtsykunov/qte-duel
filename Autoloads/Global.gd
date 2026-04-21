extends Node

signal score_changed(player_id: int, new_score: float)

var scores: Array[float] = [0.0, 0.0]

func increase_score(amount: float, player_id: int = 0) -> float:
	scores[player_id] += amount
	score_changed.emit(player_id, scores[player_id])
	return scores[player_id]

func reset() -> void:
	scores = [0.0, 0.0]
