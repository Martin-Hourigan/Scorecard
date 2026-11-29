extends Node
## Dice sounds, made in code when the game starts (no sound files): a sharp
## click when a die hits a die, a hollow knock off the wooden rim, a soft
## thud on the felt, and a light tick as each die drops into line. A few
## versions of each, picked at random, pitch nudged, louder the harder the
## hit.

const RATE := 22050
const VOICES := 10

var sounds := {}  # kind -> [AudioStreamWAV]
var _players: Array = []
var _next := 0
var played := {}  # kind -> how many times (tests)


func _ready() -> void:
	sounds.die = []
	sounds.rim = []
	sounds.felt = []
	sounds.tick = []
	for i in 4:
		sounds.die.append(_hit(0.035, 3200.0 + i * 450.0, 0.55, 0.9, 11 + i))
		sounds.rim.append(_hit(0.07, 900.0 + i * 140.0, 0.7, 0.35, 23 + i))
		sounds.felt.append(_hit(0.05, 260.0 + i * 40.0, 0.25, 0.08, 37 + i))
		sounds.tick.append(_hit(0.025, 2200.0 + i * 300.0, 0.5, 0.6, 51 + i))
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


## One knock: a burst of noise dying away over `decay` seconds, through a
## resonance at `freq` (how much ring), with `bright` of the raw noise kept.
func _hit(decay: float, freq: float, ring: float, bright: float, seed_v: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var n := int(RATE * decay * 5.0)
	var data := PackedByteArray()
	data.resize(n * 2)
	# a two-pole resonator, rung by the noise
	var w := TAU * freq / RATE
	var r := 0.985 - 0.02 * (1.0 - ring)
	var a1 := 2.0 * r * cos(w)
	var a2 := -r * r
	var y1 := 0.0
	var y2 := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := exp(-t / decay)
		var noise := rng.randf_range(-1.0, 1.0) * env
		var y := noise * (1.0 - r) * 4.0 + a1 * y1 + a2 * y2
		y2 = y1
		y1 = y
		lp += (noise - lp) * 0.3  # the noise, softened
		var s := clampf((y * ring + lp * bright) * 0.9, -1.0, 1.0)
		data.encode_s16(i * 2, int(s * 32000.0))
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
	p.pitch_scale = randf_range(0.88, 1.15)
	p.volume_db = linear_to_db(clampf(strength, 0.03, 1.0)) - 4.0
	p.play()
