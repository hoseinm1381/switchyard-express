extends SceneTree

const MAIN := preload("res://shell/main.tscn")
const Driver := preload("res://qa/reference_driver.gd")
const WARMUP_SECONDS := 5.0
const SAMPLE_SECONDS := 180.0
const SEED := 905

var shift: ShiftScreen
var intervals := PackedFloat64Array()
var started := 0
var previous := 0
var peak_trains := 0
var peak_draw_calls := 0
var peak_yard_draws := 0
var peak_yard_primitives := 0
var peak_shadows := 0
var first_memory := 0.0
var peak_memory := 0.0
var start_deliveries := 0
var sample_seconds := SAMPLE_SECONDS
var timing_only := false
var next_counters_at := 0
var next_minute := 60


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless" or "--isolated-profile" not in OS.get_cmdline_user_args():
		printerr("Run the native renderer with -- --isolated-profile.")
		quit(2)
		return
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--sample-seconds="):
			sample_seconds = clampf(argument.get_slice("=", 1).to_float(), 30.0, 1800.0)
	timing_only = "--timing-only" in OS.get_cmdline_user_args()
	var app := MAIN.instantiate()
	root.add_child(app)
	app.save = DispatchSave.new("res://.scratch/endless-profile.save")
	app._start(4, true)
	shift = app.shift
	shift.model.pending.clear()
	shift.director = EndlessDirector.new(shift.model, SEED)
	# Begin sampling when the yard has reached its busiest traffic tier.
	for tick in range(18000):
		if shift.director.tier() == 4 or shift.model.finished:
			break
		shift.director.prepare()
		Driver.drive(shift.model)
		shift.model.step()
	if shift.model.finished or shift.director.tier() != 4:
		printerr("Could not seed the late endless workload.")
		await _finish(app, 2)
		return
	shift._launch()
	physics_frame.connect(_drive)
	await create_timer(WARMUP_SECONDS).timeout
	start_deliveries = shift.model.deliveries
	first_memory = Performance.get_monitor(Performance.MEMORY_STATIC)
	peak_memory = first_memory
	started = Time.get_ticks_usec()
	RenderingServer.frame_post_draw.connect(_frame)
	print("PROFILE %s · %s · %s · seed %d · tier %d · %.0fs" % [
		RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version(),
		root.size, SEED, shift.director.tier(), sample_seconds])
	await create_timer(sample_seconds).timeout
	var stopped := Time.get_ticks_usec()
	RenderingServer.frame_post_draw.disconnect(_frame)
	if intervals.is_empty() or shift.model.finished or shift.model.deliveries == start_deliveries:
		printerr("Incomplete traffic sample: %d intervals, %d new deliveries, shift finished = %s." % [
			intervals.size(), shift.model.deliveries - start_deliveries, shift.model.finished])
		await _finish(app, 1)
		return
	var elapsed := (stopped - started) / 1000000.0
	var observed_span := (previous - started) / 1000000.0
	intervals.sort()
	var current_memory := Performance.get_monitor(Performance.MEMORY_STATIC)
	print("PROFILE %d frames / %.1fs wall = %.1f FPS · p50 %.2fms · p95 %.2fms · p99 %.2fms · max %.2fms" % [
		intervals.size() + 1, elapsed, (intervals.size() + 1) / elapsed, _percentile(0.5), _percentile(0.95),
		_percentile(0.99), maxf(intervals[-1], (elapsed - observed_span) * 1000.0)])
	print("PROFILE last completed frame at %.1fs · %.2fs until sampling ended" % [observed_span, elapsed - observed_span])
	print("PROFILE %d deliveries · %d peak active trains · %d peak draw calls · tracked memory %.1f to %.1f MiB (peak %.1f MiB)" % [
		shift.model.deliveries - start_deliveries, peak_trains, peak_draw_calls,
		first_memory / 1048576.0, current_memory / 1048576.0, peak_memory / 1048576.0])
	if shift.board is DispatchDiorama and not timing_only:
		print("PROFILE %s yard target · %d peak sampled visible yard draw calls · %d peak sampled yard primitives · %d peak sampled shadow draws" %
			[shift.board.view.size, peak_yard_draws, peak_yard_primitives, peak_shadows])
	await _finish(app, 0)


func _finish(app: Control, status: int) -> void:
	if physics_frame.is_connected(_drive):
		physics_frame.disconnect(_drive)
	app.sound.stop_all()
	app.queue_free()
	await process_frame
	await create_timer(0.4).timeout
	quit(status)


func _drive() -> void:
	Driver.drive(shift.model)


func _frame() -> void:
	var now := Time.get_ticks_usec()
	if previous > 0:
		intervals.append((now - previous) / 1000.0)
	previous = now
	peak_trains = maxi(peak_trains, shift.model.running.size())
	peak_draw_calls = maxi(peak_draw_calls, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	if shift.board is DispatchDiorama and not timing_only and now >= next_counters_at:
		next_counters_at = now + 500000
		var viewport: SubViewport = shift.board.view
		peak_yard_draws = maxi(peak_yard_draws, viewport.get_render_info(
			Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
		peak_yard_primitives = maxi(peak_yard_primitives, viewport.get_render_info(
			Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
		peak_shadows = maxi(peak_shadows, viewport.get_render_info(
			Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
	var memory := Performance.get_monitor(Performance.MEMORY_STATIC)
	peak_memory = maxf(peak_memory, memory)
	if sample_seconds > SAMPLE_SECONDS and now - started >= next_minute * 1000000:
		print("PROFILE minute %d · %d deliveries · tracked memory %.1f MiB" % [
			next_minute / 60, shift.model.deliveries - start_deliveries, memory / 1048576.0])
		next_minute += 60


func _percentile(fraction: float) -> float:
	return intervals[clampi(ceili(intervals.size() * fraction) - 1, 0, intervals.size() - 1)]
