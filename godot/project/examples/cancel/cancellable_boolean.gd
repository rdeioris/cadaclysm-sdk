# A boolean on a thread of its own, with a Stop: CadaclysmKernelTask runs the join off the main
# thread and says how it ended by signal; poll() in _process emits it. Attach to any Node.
extends Node

signal part_ready(solid: CadaclysmSolid)

var task: CadaclysmKernelTask

func _ready() -> void:
	var a := CadaclysmSolid.sphere(10)
	var b := CadaclysmSolid.sphere(8).translate(9, 0, 0)
	task = CadaclysmKernelTask.boolean(a, "join", b, CadaclysmCancel.new())
	task.finished.connect(func(solid): part_ready.emit(solid))
	task.cancelled.connect(func(): print("the join was stopped"))
	task.failed.connect(func(message): push_error(message))

# A Stop button: the token is triggered; the join stops at its next checkpoint.
func stop() -> void:
	if task:
		task.cancel()

func _process(_delta: float) -> void:
	if task and task.poll():
		task = null
