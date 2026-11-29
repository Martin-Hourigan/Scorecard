extends SceneTree
## Writes the dice sounds to WAV files to listen to:
## godot --headless --path . --script res://tests/sound_demo.gd -- <folder>
## each.wav: every version of every sound, a gap between; roll.wav: a throw
## (hits scattered over 1.5 s, louder early, as the game plays them).

const SfxScript = preload("res://scripts/sfx.gd")


func _initialize() -> void:
	var sfx = SfxScript.new()
	root.add_child(sfx)
	_go.call_deferred(sfx)


func _go(sfx) -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://"
	var rate := 22050
	var each := PackedFloat32Array()
	for kind in ["felt", "die", "rim", "tick"]:
		for w in sfx.sounds[kind]:
			each.append_array(_pcm(w))
			each.append_array(_silence(0.25, rate))
		each.append_array(_silence(0.5, rate))
	_save(each, out.path_join("each.wav"), rate)
	var roll := PackedFloat32Array()
	roll.resize(int(rate * 2.2))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for k in 40:
		var t := pow(rng.randf(), 1.7) * 1.6
		var kind: String = ["die", "felt", "felt", "rim"][rng.randi_range(0, 3)]
		var strength := clampf(1.0 - t / 1.8, 0.1, 1.0) * rng.randf_range(0.5, 1.0)
		var pcm := _pcm(sfx.sounds[kind].pick_random())
		var gain := db_to_linear(linear_to_db(strength) - 9.0)
		var at := int(t * rate)
		for i in pcm.size():
			if at + i < roll.size():
				roll[at + i] += pcm[i] * gain
	for k in 3:  # into line
		var pcm := _pcm(sfx.sounds.tick[k])
		var at := int((1.9 + k * 0.04) * rate)
		for i in pcm.size():
			if at + i < roll.size():
				roll[at + i] += pcm[i] * db_to_linear(linear_to_db(0.35) - 9.0)
	_save(roll, out.path_join("roll.wav"), rate)
	print("wrote ", out)
	quit()


func _pcm(w: AudioStreamWAV) -> PackedFloat32Array:
	var o := PackedFloat32Array()
	for i in w.data.size() / 2:
		o.append(w.data.decode_s16(i * 2) / 32768.0)
	return o


func _silence(s: float, rate: int) -> PackedFloat32Array:
	var o := PackedFloat32Array()
	o.resize(int(s * rate))
	return o


func _save(pcm: PackedFloat32Array, path: String, rate: int) -> void:
	var data := PackedByteArray()
	data.resize(pcm.size() * 2)
	for i in pcm.size():
		data.encode_s16(i * 2, int(clampf(pcm[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	w.save_to_wav(path)
