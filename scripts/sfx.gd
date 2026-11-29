extends Node
## Dice sounds, made in code when the game starts (no sound files): heavy
## dice on velvet. Every sound is mostly a low, soft-edged thump - a sine
## that drops a little in pitch as it dies, with a breath of muffled noise on
## top - and none starts at full loudness (a few milliseconds' swell, so no
## click). Die on die: a dull wooden clack; off the rim: a hollow knock; on
## the felt: a soft thud; dropping into line: a light tap. A few versions of
## each, louder the harder the hit, played through a "Dice" bus that takes
## the top off (low-pass) and adds a little room.

const RATE := 22050
const VOICES := 10

## kind: [body pitch Hz (versions spread above it), how long it rings (s),
## the clack on top: pitch Hz and how much, the muffled noise: cut-off Hz and
## how much]
## (Pitched for a phone speaker too: they barely play below ~250 Hz, so the
## thump's weight sits low but each has some muffled middle to be heard by.)
const KINDS := {
	"felt": [150.0, 0.045, 420.0, 0.3, 900.0, 0.5],
	"die": [230.0, 0.035, 640.0, 0.45, 1500.0, 0.3],
	"rim": [270.0, 0.055, 480.0, 0.35, 1100.0, 0.25],
	"tick": [380.0, 0.022, 1000.0, 0.2, 1300.0, 0.15],
}
const ATTACK := 0.004  # s of swell at the start of every sound

var sounds := {}  # kind -> [AudioStreamWAV]
var _players: Array = []
var _next := 0
var played := {}  # kind -> how many times (tests)


func _ready() -> void:
	_make_bus()
	for kind in KINDS:
		sounds[kind] = []
		for i in 4:
			sounds[kind].append(_knock(KINDS[kind], 1.0 + i * 0.07, kind.hash() + i))
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "Dice"
		add_child(p)
		_players.append(p)


func _make_bus() -> void:
	if AudioServer.get_bus_index("Dice") >= 0:
		return
	AudioServer.add_bus()
	var b := AudioServer.bus_count - 1
	AudioServer.set_bus_name(b, "Dice")
	AudioServer.set_bus_send(b, "Master")
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 2600.0
	AudioServer.add_bus_effect(b, lp)
	var room := AudioEffectReverb.new()
	room.room_size = 0.25
	room.damping = 0.8
	room.wet = 0.12
	room.dry = 1.0
	AudioServer.add_bus_effect(b, room)


## One knock: k as in KINDS, `pitch` scaling its frequencies.
func _knock(k: Array, pitch: float, seed_v: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var body: float = k[0] * pitch
	var ring: float = k[1]
	var clack: float = k[2] * pitch
	var clack_amt: float = k[3]
	var cut: float = k[4]
	var noise_amt: float = k[5]
	var n := int(RATE * ring * 6.0)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase := 0.0
	var phase2 := 0.0
	var a := 1.0 - exp(-TAU * cut / RATE)  # one-pole low-pass, twice over
	var lp1 := 0.0
	var lp2 := 0.0
	var peak := 0.0
	for i in n:
		var t := float(i) / RATE
		var swell := clampf(t / ATTACK, 0.0, 1.0)
		swell = swell * swell * (3.0 - 2.0 * swell)  # eased: no click
		var env := exp(-t / ring) * swell
		var f := body * (1.0 + 0.35 * exp(-t / 0.012))  # drops a little as it dies
		phase += TAU * f / RATE
		var s := sin(phase) * env
		if clack_amt > 0.0:
			phase2 += TAU * clack / RATE
			s += sin(phase2) * exp(-t / (ring * 0.45)) * swell * clack_amt
		lp1 += (rng.randf_range(-1.0, 1.0) - lp1) * a
		lp2 += (lp1 - lp2) * a
		s += lp2 * 3.0 * noise_amt * exp(-t / (ring * 0.6)) * swell
		buf[i] = s
		peak = maxf(peak, absf(s))
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var v := tanh(buf[i] / peak * 1.2) * 0.8  # gently rounded, never clipped
		data.encode_s16(i * 2, int(v * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


## strength 0..1: how hard.
func play(kind: String, strength: float) -> void:
	if not sounds.has(kind) or strength <= 0.02:
		return
	played[kind] = played.get(kind, 0) + 1
	var p: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = sounds[kind].pick_random()
	p.pitch_scale = randf_range(0.93, 1.07)
	p.volume_db = linear_to_db(clampf(strength, 0.05, 1.0)) - 9.0  # many at once stay under the top
	p.play()
