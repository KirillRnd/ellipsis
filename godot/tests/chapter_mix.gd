extends SceneTree
## Use real time. Read only Godot mixer taps, never the microphone or system volume.
const Chapter := preload("res://scenes/Chapter.tscn")
var taps := {}
var failures := 0

func _initialize() -> void:
	root.get_node("Progress").persistence_enabled = false
	_run.call_deferred()

func _run() -> void:
	for bus in ["Music","Dialogue","UI","SFX_Player","SFX_Waves","Master"]:
		var tap := AudioEffectCapture.new()
		tap.buffer_length = 4.0
		taps[bus] = tap
		AudioServer.add_bus_effect(AudioServer.get_bus_index(bus),tap)
	var chapter = Chapter.instantiate()
	root.add_child(chapter)
	await create_timer(.65).timeout
	chapter.move("ferry")
	await create_timer(1.34).timeout
	_measure("greeting",["Music","Dialogue","Master"])
	chapter.speech.skip()
	chapter.document("book")
	await create_timer(.4).timeout
	chapter.close_page()
	chapter.place(Vector2(595,588))
	await create_timer(.25).timeout
	chapter.tool("fire")
	await create_timer(.92).timeout
	_measure("book and volley",["Music","UI","SFX_Player","SFX_Waves","Master"],true)
	if not chapter.waves.partial.has("ferry.02") or not chapter.model.s.results.is_empty():
		push_error("One front should light only one window, without choosing an outcome")
		failures += 1
	chapter.queue_free()
	await create_timer(.85).timeout
	for bus in taps:
		var index := AudioServer.get_bus_index(bus)
		for i in AudioServer.get_bus_effect_count(index):
			if AudioServer.get_bus_effect(index,i)==taps[bus]:
				AudioServer.remove_bus_effect(index,i)
				break
	print("chapter_mix: %d failures" % failures)
	quit(0 if failures==0 else 1)

func _measure(label: String, expected: Array, quiet:=false) -> void:
	for bus in taps:
		var tap: AudioEffectCapture = taps[bus]
		var count := tap.get_frames_available()
		var peak := 0.0
		var total := 0.0
		var data := tap.get_buffer(count)
		for sample in data:
			total += sample.length_squared()
			peak = maxf(peak,maxf(absf(sample.x),absf(sample.y)))
		var rms := sqrt(total / maxi(1,2*count))
		print("%s / %s: %d frames, peak %.1f dBFS, RMS %.1f dBFS" % [label,bus,count,linear_to_db(peak),linear_to_db(rms)])
		if bus in expected and peak<.0001:
			push_error("Missing signal on "+bus)
			failures += 1
		if bus=="Master" and peak>1.0:
			push_error("Mixer clipped")
			failures += 1
		if quiet and bus=="Dialogue" and data.size()>300:
			for i in range(count/2,count):
				if data[i].length_squared()>.00001:
					push_error("Voice still active after closing the conversation")
					failures += 1
					break
