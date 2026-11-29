extends Node
## A run: fight after fight across the table. Your turn: roll the dice (up to
## three times, keeping any you like on the shelf; after the last throw they
## all line up), then use one box on your scorecard. The card has a row for
## each pattern (a pair, a full house, 4 in a row...); a box does its thing
## with the dice that make it; used, it's crossed out - one that doesn't fit
## can still be used, for nothing. When every box is crossed out, the card is
## fresh again. Then the enemy does what it showed it would.
## The run is a map (Slay the Spire style): pick a path up through fights,
## elites, shops and rest stops to the boss. Fights pay gold; shops sell
## equipment, a die and a mend; rest stops heal and let you change gear.
## What you hold (left hand, right hand, an accessory) changes rows: a sword
## makes the pair a Slash. Some change a die too, some add rows (the talisman
## brings the d20 and its own rows). After each fight you take one of three
## finds, then can change what you hold. The last fight is the boss.
## Held sideways or upright, the table is laid out to suit (scripts/layout.gd);
## the menu's ROTATION button picks: AUTO (follows the phone), PORTRAIT,
## LANDSCAPE.

const Data = preload("res://scripts/data.gd")
const Rules = preload("res://scripts/rules.gd")
const TableScript = preload("res://scripts/table.gd")
const HudScript = preload("res://scripts/hud.gd")
const Update = preload("res://scripts/update.gd")
const Pal = preload("res://scripts/pal.gd")
const Layout = preload("res://scripts/layout.gd")
const RunMap = preload("res://scripts/run_map.gd")

const ROTATIONS := ["auto", "portrait", "landscape"]
const SETTINGS := "user://settings.cfg"

const ENEMY_BEAT := 0.6  # pause before the enemy acts

var table
var hud
var L := {}  # the layout in use
var rotation := "auto"  # the ROTATION setting
var follow_screen := true  # lay out to the screen's shape (tests turn it off)
var mode := "menu"  # menu, map, fight, reward, equip, shop, over
var won := false
var busy := false  # the enemy's turn is playing out

# the run
var gear := {}  # slot (left, right, accessory) -> item, or ""
var bag: Array = []  # items you carry but don't hold
var extra_d6 := 0  # d6s found on the way
var picked := ""  # equip screen: the bag item picked up
var charms: Array = []  # charms found (as many as you like)
var upgraded: Array = []  # items made + (at a rest stop, or bought)
var charm_kick := {}  # charm -> s left wiggling (it just did something)
var _gamble_done := false  # the gambler's token: once a turn
var hp := 0
var max_hp := 0
var finds: Array = []  # the three on offer after a fight
var gold := 0
var places: Array = []  # the map (see run_map.gd)
var at := -1  # the place you're at (-1: not on the map yet)
var shop: Array = []  # [what, price, sold]

# the fight
var enemy := {}  # kind, def, hp, block, grow, move
var block := 0
var card: Array = []  # {id, def, used, wrote}
var rolls_left := 0
var rolled := false
var selected := ""
var popups: Array = []  # [enemy or you, text, colour, time left]
var sheet := 0.0  # upright: how far the scorecard is drawn up (0 tucked away, 1 all showing)
var sheet_to := 0.0  # where it's sliding to
var sheet_held := false  # a finger is dragging it
var shake := {"enemy": 0.0, "you": 0.0}

# scripted (tests): dice values set directly
var fixed_d6: Array = []
var fixed_d20 := 0

# updates
var update_state := ""
var update_tag := ""
var update_url := ""
var update_page := ""
var update_asked := false
var update_note := 0.0
var http: HTTPRequest
var download: HTTPRequest


func _ready() -> void:
	_load_settings()
	L = Layout.get_layout(_upright_now())
	get_tree().root.content_scale_size = L.size
	table = TableScript.new()
	add_child(table)
	table.build(L)
	table.settled.connect(_on_settled)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = HudScript.new()
	hud.game = self
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(hud)
	if FileAccess.file_exists(Update.APK):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Update.APK))
	if OS.has_feature("mobile"):
		_check_update()
	table.set_dice(Rules.dice_for(Data.START_GEAR, 0))  # on the table behind the menu
	_dev_args.call_deferred()


## For screenshots: --run (straight into the first fight), --fight <n>,
## --gear a,b,c, --upright (the window stood on end, as a phone held upright).
func _dev_args() -> void:
	var args := OS.get_cmdline_args()
	for i in args.size():
		var v: String = args[i + 1] if i + 1 < args.size() else ""
		match args[i]:
			"--upright":
				DisplayServer.window_set_size(Vector2i(648, 1152))
			"--run":
				new_run()
			"--enemy":
				new_run()
				_start_fight(v)
			"--gear":  # left,right,accessory
				var p := v.split(",")
				gear = {"left": p[0], "right": p[1], "accessory": p[2] if p.size() > 2 else ""}
				_start_fight(enemy.get("kind", "rat"))
			"--rest":
				new_run()
				bag = ["bow"]
				mode = "rest"
			"--charms":  # a,b,c
				charms = Array(v.split(","))
			"--shop":
				new_run()
				gold = 90
				_open_shop()
			"--equip":
				new_run()
				bag = ["dagger", "greatsword", "bow", "coin"]
				mode = "equip"


# ── The run ────────────────────────────────────────────────────────────────────

func new_run() -> void:
	gear = Data.START_GEAR.duplicate()
	bag = []
	charms = []
	upgraded = []
	extra_d6 = 0
	picked = ""
	max_hp = Data.PLAYER.hp
	hp = max_hp
	gold = 0
	won = false
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	places = RunMap.make(rng)
	at = -1
	mode = "map"


func count_of(key: String) -> int:
	var n := 0
	for s in gear:
		if gear[s] != "":
			n += int(Rules.item(gear[s], upgraded).get(key, 0))
	return n


# ── The map ────────────────────────────────────────────────────────────────────

## The places you can go next: the first floor to start, then where the
## paths from here lead.
func reachable() -> Array:
	if at < 0:
		var out := []
		for i in places.size():
			if places[i].floor == 0:
				out.append(i)
		return out
	return places[at].next


func place_kind() -> String:
	return places[at].kind if at >= 0 else ""


## Go to a place: a fight (or elite, or the boss), a shop, or a rest stop.
func travel(i: int) -> void:
	if mode != "map" or not i in reachable():
		return
	at = i
	var p: Dictionary = places[i]
	p.seen = true
	match p.kind:
		"fight":
			var pool: Array = Data.FIGHTS[0 if p.floor < 3 else 1]
			_start_fight(pool.pick_random())
		"elite":
			_start_fight(Data.ELITES.pick_random())
		"boss":
			_start_fight(Data.BOSS)
		"shop":
			_open_shop()
		"rest":
			mode = "rest"  # rest, or upgrade something


# ── A rest stop: rest (heal) or upgrade an item ────────────────────────────────

func rest_heal() -> void:
	if mode != "rest":
		return
	_heal(int(ceil(max_hp * Data.REST)))
	picked = ""
	mode = "equip"


## What could be upgraded: everything held or in the bag, not yet +.
func upgradable() -> Array:
	var all: Array = gear.values().filter(func(g): return g != "") + bag
	var out := []
	for g in all:
		if not g in out and not g in upgraded and Data.PLUS.has(g):
			out.append(g)
	return out


func upgrade(item_name: String) -> bool:
	if not item_name in upgradable():
		return false
	upgraded.append(item_name)
	if mode == "rest":
		picked = ""
		mode = "equip"
	return true


# ── The shop ───────────────────────────────────────────────────────────────────

func _open_shop() -> void:
	var owned: Array = bag + gear.values()
	var items: Array = Data.GEAR.keys().filter(func(g): return not owned.has(g))
	items.shuffle()
	shop.clear()
	for g in items.slice(0, 3):
		shop.append([g, Data.PRICES.item, false])
	var new_charms: Array = Data.CHARMS.keys().filter(func(c): return not charms.has(c))
	new_charms.shuffle()
	for c in new_charms.slice(0, 2):
		shop.append([c, Data.PRICES.charm, false])
	var can: Array = upgradable()
	if not can.is_empty():
		shop.append(["up:" + can.pick_random(), Data.UPGRADE_PRICE, false])
	shop.append(["die", Data.PRICES.die, false])
	shop.append(["mend", Data.PRICES.mend, false])
	mode = "shop"


func buy(k: int) -> bool:
	if mode != "shop" or k < 0 or k >= shop.size():
		return false
	var s: Array = shop[k]
	if s[2] or gold < s[1] or (s[0] == "mend" and hp >= max_hp):
		return false
	gold -= s[1]
	match s[0]:
		"die":
			extra_d6 += 1
		"mend":
			hp = mini(max_hp, hp + Data.MEND)
		_:
			if s[0].begins_with("up:"):
				upgraded.append(s[0].substr(3))
			elif Data.CHARMS.has(s[0]):
				charms.append(s[0])
				_kick(s[0])
			else:
				bag.append(s[0])
	s[2] = s[0] != "mend"  # mends can be bought again
	return true


func leave_shop() -> void:
	if mode == "shop":
		picked = ""
		mode = "equip"  # put on what you bought


# ── A fight ────────────────────────────────────────────────────────────────────

func _start_fight(kind: String) -> void:
	mode = "fight"
	var def: Dictionary = Data.ENEMIES[kind]
	enemy = {"kind": kind, "def": def, "hp": int(def.hp), "block": 0, "grow": 0, "move": 0}
	card.clear()
	for e in Rules.card_for(gear, upgraded):
		e.used = false
		e.wrote = 0
		card.append(e)
	block = 0
	table.set_dice(Rules.dice_for(gear, extra_d6, upgraded))
	_new_turn()
	if charms.has("knot"):
		block += Data.CHARM_NUMBERS.knot
		_kick("knot")


func _new_turn() -> void:
	rolls_left = Data.PLAYER.rolls + count_of("rolls")
	rolled = false
	selected = ""
	block = 0
	_gamble_done = false
	table.release_all()


func intent() -> Array:
	var moves: Array = enemy.def.moves
	return moves[enemy.move % moves.size()]


# ── Your turn ──────────────────────────────────────────────────────────────────

func can_roll() -> bool:
	return mode == "fight" and not busy and rolls_left > 0 and table.state == "idle" and table.kept.size() < table.dice.size()


func roll() -> void:
	if not can_roll():
		return
	rolls_left -= 1
	selected = ""
	if not fixed_d6.is_empty():  # tests: no physics
		_set_fixed()
		_on_settled()
		return
	table.roll()


func _set_fixed() -> void:
	var k := 0
	for d in table.dice:
		if d.sides != 20:
			if not table.kept.has(d):
				d.set_meta("fixed", fixed_d6[k % fixed_d6.size()])
			k += 1
		elif not table.kept.has(d):
			d.set_meta("fixed", fixed_d20)


func _on_settled() -> void:
	rolled = true
	# the gambler's token: a 6 on the turn's first throw, a roll back
	if charms.has("gambler") and not _gamble_done and rolls_left == Data.PLAYER.rolls + count_of("rolls") - 1:
		_gamble_done = true
		if dice_values().has(6):
			rolls_left += 1
			_kick("gambler")
	if rolls_left <= 0:  # the last throw: all of them in one line
		table.final_line_up(fixed_d6.is_empty())


## Every die's number, the d20 too (it counts toward any pattern).
func dice_values() -> Array:
	if not fixed_d6.is_empty():
		var out := []
		for d in table.dice:
			out.append(int(d.get_meta("fixed", 1)))
		return out
	return table.values()


func d20() -> int:
	if not fixed_d6.is_empty():
		for d in table.dice:
			if d.sides == 20:
				return int(d.get_meta("fixed", 1))
		return 0
	return table.d20_value()


## What a box would do now (-1: its pattern isn't on the dice). The
## whetstone's +2 on the pair row counts.
func preview(entry: Dictionary) -> int:
	var n := Rules.amount(entry.def, dice_values(), d20())
	if n >= 0 and entry.id == "pair" and charms.has("whetstone"):
		n += Data.CHARM_NUMBERS.whetstone
	return n


func toggle_keep(d) -> void:
	if mode == "fight" and rolled and rolls_left > 0 and not busy:
		table.toggle_keep(d)


## A box tapped: the first tap picks it, the same one again uses it.
func tap_box(id: String) -> void:
	if mode != "fight" or busy or not rolled or table.state != "idle":
		return
	var entry := _entry(id)
	if entry.is_empty() or entry.used:
		return
	if selected != id:
		selected = id
		return
	use_box(id)


func _entry(id: String) -> Dictionary:
	for e in card:
		if e.id == id:
			return e
	return {}


func use_box(id: String) -> void:
	var e := _entry(id)
	var n := preview(e)
	e.used = not e.def.get("always", false)  # an always box stays, ready for next turn
	e.wrote = maxi(n, 0)
	selected = ""
	sheet_to = 0.0
	if n > 0:
		if id == "pair" and charms.has("whetstone"):
			_kick("whetstone")
		match e.def.effect:
			"damage":
				hit_enemy(n)
			"block":
				block += n
				_pop("you", "+%d" % n, Color(0.55, 0.7, 0.85))
			"heal":
				_heal(n)
		_passives(Rules.used(e.def.need, dice_values(), d20()))
	if card.all(func(x): return x.used or x.def.get("always", false)):  # a full card: fresh again
		for x in card:
			x.used = false
			x.wrote = 0
	if enemy.hp <= 0:
		_enemy_down()
		return
	_enemy_turn()


## What charms and the herb pouch do after a box that did something, with
## the dice it used.
func _passives(used: Array) -> void:
	var high := used.filter(func(v): return v >= 5).size()
	if charms.has("mending") and high > 0:
		_heal(high * Data.CHARM_NUMBERS.mending)
		_kick("mending")
	if count_of("heal_high") > 0 and high > 0:
		_heal(high * count_of("heal_high"))
	var ones := used.filter(func(v): return v == 1).size()
	if charms.has("iron_ring") and ones > 0:
		block += ones * Data.CHARM_NUMBERS.iron_ring
		_kick("iron_ring")
	if charms.has("snake_eyes") and dice_values().filter(func(v): return v == 1).size() >= 2:
		hit_enemy(Data.CHARM_NUMBERS.snake_eyes)
		_kick("snake_eyes")


func _heal(n: int) -> void:
	var before := hp
	hp = mini(max_hp, hp + n)
	if hp > before:
		_pop("you", "+%d" % (hp - before), Color(0.5, 0.8, 0.45))


func _kick(charm: String) -> void:
	charm_kick[charm] = 0.4


func hit_enemy(n: int) -> void:
	var soak := mini(enemy.block, n)
	enemy.block -= soak
	enemy.hp -= n - soak
	shake.enemy = 0.25
	_pop("enemy", "-%d" % (n - soak), Pal.RED if n > soak else Color(0.55, 0.7, 0.85))


# ── The enemy's turn ───────────────────────────────────────────────────────────

func _enemy_turn() -> void:
	busy = true
	if fixed_d6.is_empty():
		await get_tree().create_timer(ENEMY_BEAT).timeout
	enemy.block = 0
	var m := intent()
	match m[0]:
		"attack":
			var n: int = m[1] + enemy.grow
			var soak := mini(block, n)
			block -= soak
			hp -= n - soak
			if n - soak > 0:
				shake.you = 0.25
			_pop("you", "-%d" % (n - soak), Pal.RED)
		"block":
			enemy.block = m[1]
		"grow":
			enemy.grow += m[1]
	enemy.move += 1
	busy = false
	if hp <= 0:
		hp = 0
		mode = "over"
		won = false
		return
	_new_turn()


func _enemy_down() -> void:
	if place_kind() == "boss" or at < 0:
		mode = "over"
		won = true
		return
	var elite := place_kind() == "elite"
	var got: int = Data.GOLD.elite if elite else Data.GOLD.fight
	got += randi_range(0, Data.GOLD.spread)
	gold += got
	_pop("you", "+%d GOLD" % got, Pal.GOLD)
	if elite:  # an elite always gives a charm
		var new_charms: Array = Data.CHARMS.keys().filter(func(c): return not charms.has(c))
		if not new_charms.is_empty():
			var c: String = new_charms.pick_random()
			charms.append(c)
			_kick(c)
	mode = "reward"
	var owned: Array = bag + gear.values() + charms
	var pool: Array = Data.FINDS.filter(func(f): return (f == "die" and not elite) or (f != "die" and not owned.has(f) and not (elite and Data.CHARMS.has(f))))
	pool.shuffle()
	finds = pool.slice(0, 3)


## A find taken: equipment into the bag or a die for the run; then the equip
## screen.
func take(find: String) -> void:
	if mode != "reward" or not find in finds:
		return
	if find == "die":
		extra_d6 += 1
	elif Data.CHARMS.has(find):
		charms.append(find)
		_kick(find)
	else:
		bag.append(find)
	picked = ""
	mode = "equip"


## The equip screen done: back to the map.
func done_equipping() -> void:
	if mode != "equip":
		return
	mode = "map"


## Put a bag item in a slot. A hand item in either hand, a two-handed one
## takes both (whatever was in them goes back in the bag), an accessory in
## the accessory slot. False if it can't go there.
func equip(item: String, slot: String) -> bool:
	if not bag.has(item):
		return false
	var it: Dictionary = Data.GEAR[item]
	if (it.slot == "accessory") != (slot == "accessory"):
		return false
	bag.erase(item)
	match it.slot:
		"two":
			for s in ["left", "right"]:
				unequip(s)
			gear.right = item
		"hand":
			if gear.right != "" and Data.GEAR[gear.right].slot == "two":
				unequip("right")
			unequip(slot)
			gear[slot] = item
		_:
			unequip("accessory")
			gear.accessory = item
	return true


## Take what's in a slot back into the bag (a two-handed item, from either hand).
func unequip(slot: String) -> void:
	if slot == "left" and gear.right != "" and Data.GEAR[gear.right].slot == "two":
		slot = "right"
	if gear[slot] != "":
		bag.append(gear[slot])
		gear[slot] = ""


## A number rising off the enemy's card or your health ("enemy" / "you").
func _pop(at: String, text: String, col: Color) -> void:
	popups.append([at, text, col, 0.8])


func _process(delta: float) -> void:
	update_note -= delta
	if follow_screen and _upright_now() != L.upright:
		set_layout(_upright_now())
	for k in shake:
		shake[k] = maxf(0.0, shake[k] - delta)
	for k in charm_kick:
		charm_kick[k] = maxf(0.0, charm_kick[k] - delta)
	if not sheet_held:
		sheet = move_toward(sheet, sheet_to, delta * 5.0)
	for p in popups:
		p[3] -= delta
	popups = popups.filter(func(p): return p[3] > 0.0)
	hud.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:  # a phone's back: to the menu; on it, quit
		if mode == "menu":
			get_tree().quit()
		else:
			mode = "menu"


# ── Turning the phone ──────────────────────────────────────────────────────────

## Whether to lay the table out upright: the screen is taller than wide.
func _upright_now() -> bool:
	var s := DisplayServer.window_get_size()
	return s.y > s.x


func set_layout(upright: bool) -> void:
	L = Layout.get_layout(upright)
	get_tree().root.content_scale_size = L.size
	table.set_layout(L)


## The ROTATION button: AUTO, PORTRAIT, LANDSCAPE in turn; kept for next time.
func next_rotation() -> void:
	rotation = ROTATIONS[(ROTATIONS.find(rotation) + 1) % ROTATIONS.size()]
	_apply_rotation()
	var cf := ConfigFile.new()
	cf.set_value("screen", "rotation", rotation)
	cf.save(SETTINGS)


func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS) == OK:
		rotation = str(cf.get_value("screen", "rotation", "auto"))
	if not rotation in ROTATIONS:
		rotation = "auto"
	_apply_rotation()


func _apply_rotation() -> void:
	match rotation:
		"auto":
			DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR)
		"landscape":
			DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
		"portrait":
			DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_PORTRAIT)


# ── Updates (phones) ───────────────────────────────────────────────────────────

func _check_update() -> void:
	if http == null:
		http = HTTPRequest.new()
		add_child(http)
		http.request_completed.connect(_on_release)
	update_state = "checking"
	if http.request(Update.API, ["User-Agent: Scorecard", "Accept: application/vnd.github+json"]) != OK:
		update_state = "failed"


func _on_release(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var rel := {}
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		rel = Update.read_release(body.get_string_from_utf8())
	if rel.is_empty():
		update_state = "failed"
		return
	update_tag = rel.tag
	update_url = rel.url
	update_page = rel.page
	update_state = "new" if Update.newer(update_tag, Update.current()) else "latest"
	if update_state == "latest" and update_asked:
		update_note = 2.0
	update_asked = false


func _download_update() -> void:
	if download == null:
		download = HTTPRequest.new()
		download.use_threads = true
		download.download_file = Update.APK
		add_child(download)
		download.request_completed.connect(_on_downloaded)
	update_state = "downloading"
	if download.request(update_url, ["User-Agent: Scorecard"]) != OK:
		update_state = "download_failed"


func _on_downloaded(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or not FileAccess.file_exists(Update.APK):
		update_state = "download_failed"
		return
	update_state = "ready"
	Update.install()


func update_label() -> String:
	match update_state:
		"checking":
			return "CHECKING..."
		"latest":
			return "NO NEW VERSION" if update_note > 0.0 else "CHECK FOR UPDATES"
		"new":
			return "UPDATE TO " + update_tag
		"downloading":
			var size := download.get_body_size()
			if size > 0:
				return "DOWNLOADING %d" % (100 * download.get_downloaded_bytes() / size)
			return "DOWNLOADING..."
		"ready":
			return "INSTALL " + update_tag
		"download_failed":
			return "FAILED. RETRY"
	return "CHECK FOR UPDATES"


func update_tap() -> void:
	match update_state:
		"new", "download_failed":
			if OS.get_name() == "Android":
				_download_update()
			else:
				OS.shell_open(update_page)
		"ready":
			Update.install()
		"checking", "downloading":
			pass
		_:
			update_asked = true
			_check_update()
