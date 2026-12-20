# Cancelling kernel calls (docs/superpowers/specs/2026-12-17-kernel-cancellation-design.md 5):
# CadaclysmCancel, the *_cancellable methods and CadaclysmKernelTask. The outcome is asserted, not the
# latency: a library without the kernel's checkpoints runs a triggered call to its end, then
# fails it as cancelled.
extends "res://test/suite.gd"

# Two overlapping spheres: a curved boolean that takes a while.
func spheres() -> Array:
	return [CadaclysmSolid.sphere(10), CadaclysmSolid.sphere(8).translate(9, 0, 0)]

func shape(s: Array) -> Array:
	return [s[0].face_count, s[0].mass()["volume"], s[1].face_count, s[1].mass()["volume"]]

func test_an_untriggered_token_gives_the_plain_result():
	var s := spheres()
	var plain: float = s[0].join(s[1]).mass()["volume"]
	var cancel := CadaclysmCancel.new()
	var joined: CadaclysmSolid = s[0].join_cancellable(s[1], cancel)
	ok(joined != null, Cadaclysm.last_error())
	near(joined.mass()["volume"], plain, 1e-6 * plain)
	eq(cancel.is_triggered(), false)
	near(s[0].mass_cancellable(cancel)["volume"], s[0].mass()["volume"], 1e-9)

func test_a_triggered_token_cancels_the_call_and_leaves_the_inputs():
	var s := spheres()
	var before := shape(s)
	var cancel := CadaclysmCancel.new()
	cancel.trigger()
	eq(cancel.is_triggered(), true)
	eq(s[0].join_cancellable(s[1], cancel), null)
	ok(CadaclysmCancel.last_error_cancelled(), Cadaclysm.last_error())
	ok(Cadaclysm.last_error().begins_with("cancelled"), Cadaclysm.last_error())
	eq(shape(s), before, "the inputs are unchanged")
	eq(s[0].mass_cancellable(cancel), {}, "sticky: the token stays triggered")
	eq(s[0].mesh_cancellable(cancel), null)
	# the thread is not left armed: a plain call after the cancelled ones runs
	ok(s[0].join(s[1]) != null, Cadaclysm.last_error())
	eq(CadaclysmCancel.last_error_cancelled(), false)

func test_a_timeout_cancels():
	var s := spheres()
	var cancel := CadaclysmCancel.with_timeout(1e-9)
	eq(s[0].cut_cancellable(s[1], cancel), null)
	ok(CadaclysmCancel.last_error_cancelled(), Cadaclysm.last_error())
	eq(CadaclysmCancel.with_timeout(0), null)

func test_a_task_cancelled_from_this_thread_signals_cancelled():
	var s := spheres()
	var before := shape(s)
	# deterministic: the token is triggered before the thread starts, so its call starts armed
	# with a triggered token -- no timer racing the boolean
	var cancel := CadaclysmCancel.new()
	cancel.trigger()
	var task := CadaclysmKernelTask.boolean(s[0], "join", s[1], cancel)
	var heard := []
	task.cancelled.connect(func(): heard.append("cancelled"))
	task.finished.connect(func(_solid): heard.append("finished"))
	task.failed.connect(func(m): heard.append("failed: " + m))
	task.cancel()   # idempotent
	eq(task.wait(), false, task.error())
	eq(heard, ["cancelled"])
	ok(task.is_cancelled())
	ok(task.error().begins_with("cancelled"), task.error())
	eq(task.result(), null)
	eq(task.get_cancel_token().is_triggered(), true)
	eq(shape(s), before, "the inputs are unchanged")
	# the signal came after the thread left the library: the inputs can go at once
	s[0].close()
	s[1].close()

func test_a_task_left_alone_finishes_with_the_plain_result():
	var s := spheres()
	var plain: float = s[0].common(s[1]).mass()["volume"]
	var task := CadaclysmKernelTask.boolean(s[0], "common", s[1], CadaclysmCancel.new())
	var heard := []
	task.finished.connect(func(solid): heard.append(solid))
	while not task.poll():
		OS.delay_msec(5)
	eq(heard.size(), 1)
	near(heard[0].mass()["volume"], plain, 1e-6 * plain)
	eq(task.poll(), true)
	eq(task.wait(), true)
	eq(heard.size(), 1, "the signal is emitted once")
	eq(task.result(), heard[0])
	eq(CadaclysmKernelTask.boolean(s[0], "xor", s[1], null), null)
