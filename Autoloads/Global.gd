extends Node

signal score_changed(new_score: float)

var score: float = 0.0

func increase_score(amount: float) -> float:
	score += amount
	score_changed.emit(score)
	return score

func reset() -> void:
	score = 0.0
