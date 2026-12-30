extends CanvasLayer
## Shows the controls that make sense at the moment.

@export var guy: Guy

@onready var label: Label = $Label


func _process(_delta: float) -> void:
	match guy.state:
		Guy.State.FREE:
			var lines := ["WASD  walk", "Mouse  look around (click to start, Esc to stop)", "F  scratch head", "C  lie down"]
			if guy.plate:
				lines.append("E  put the plate down")
			elif guy.plate_in_reach():
				lines.append("E  pick up the plate")
			label.text = "\n".join(lines)
		Guy.State.SLEEPING:
			label.text = "C  get up"
		_:
			label.text = ""
