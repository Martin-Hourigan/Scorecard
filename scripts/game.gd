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
const StageScript = preload("res://scripts/stage.gd")
const Update = preload("res://scripts/update.gd")
const Pal = preload("res://scripts/pal.gd")
const Layout = preload("res://scripts/layout.gd")
const RunMap = preload("res://scripts/run_map.gd")

const ROTATIONS := ["auto", "portrait", "landscape"]
const SETTINGS := "user://settings.cfg"

const ENEMY_BEAT := 0.6  # pause before the enemy acts

var table
var hud
var hud_vp: SubViewport
var stage  # the enemies' end of the table (3D)
var L := {}  # the layout in use
var rotation := "auto"  # the ROTATION setting
var small_numbers := true  # the SMALL NUMBERS setting (Rules.small)
var symbol_mode := false  # the SYMBOL DICE setting: orange / blue / green dice, symbols, slots (Data.SYM_*)
var marked_mode := true  # the MARKED DICE setting: five dice, a number and a mark on every face (Data.MARKED_DICE)
var enchants := {}  # symbol dice: enchantments on this fight (id -> how many)
var picks: Array = []  # symbol dice: the dice tapped for the row picked (indices)
var mixed_flip := false  # symbol dice: orange and blue together - false: next is a hit, true: block
var fixed_amounts := true  # the FIXED AMOUNTS setting (Rules.fixed): a pattern does the same whatever numbers make it
var auto_card := true  # the AUTO CARD setting: upright, the scorecard tucks away for a throw, up again once the dice line up
var all_in_view := true  # the enemies along the top, no looking up (the only view now; LOOK UP kept for later)
var options_open := false
var keywords_open := false  # OPTIONS > KEYWORDS: what each name means  # the options sheet open (from the menu, or the cog in a run): the enemies along the top, no looking up (else LOOK UP)
var follow_screen := true  # lay out to the screen's shape (tests turn it off)
var mode := "menu"  # menu, map, fight, reward, equip, shop, over
var won := false
var busy := false  # the enemy's turn is playing out

# the run
var gear := {}  # slot (left, right, accessory) -> item, or ""
var bag: Array = []  # items you carry but don't hold
var extra_dice: Array = []  # dice found on the way (their sides: 2 a coin, 4, 6, 8, 10)
var picked := ""  # equip screen: the bag item picked up
var charms: Array = []  # charms found (as many as you like)
var upgraded: Array = []  # items made + (at a rest stop, or bought)
var charm_kick := {}  # charm -> s left wiggling (it just did something)
var _gamble_done := false  # the gambler's token: once a turn
var hp := 0
var max_hp := 0
var finds: Array = []  # the three on offer after a fight
var reward_pick := ""  # the find tapped once: shown laid on the scorecard (tapped again: taken)
var gold := 0
var places: Array = []  # the map (see run_map.gd)
var overlays := {}  # overlay cards on your scorecard: row (or a special's own id) -> overlay
var map_lines: Array = []  # lines drawn on this act's map: PackedVector2Arrays, 0-1 across the map sheet
var map_peek := false  # the map open over whatever you're doing (looking, not travelling)
var event := ""  # the event stop you're at
var seen_events: Array = []  # this act's (an event doesn't come round twice in an act)
var act := 0  # which act (Data.ACTS) you're in
var boss_pick := 0  # which of the act's two bosses waits at the top
var next_act := false  # the act's boss beaten: after its finds, the next act
var start_act := 0  # dev: --act
var at := -1  # the place you're at (-1: not on the map yet)
var shop: Array = []  # [what, price, sold]

# the fight
var enemies: Array = []  # 6 places (0-2 front, 3-5 back): {kind, def, hp, block, grow, move, shake} or null
var target := -1  # the enemy picked
var acted := false  # a box used this turn
var spent: Array = []  # dice used this turn (indices)
var look := 0.0  # how far you look up from the table at the enemies (0 the table, 1 them)
var look_to := 0.0
var look_held := false
var expanded := -1  # an enemy's card opened up big (its place), or -1
var anims: Array = []  # [kind (lunge / slash / claw), enemy place (-1: you), time left]
const ANIM_TIME := 0.3
const SWAP_SPEED := 6.0  # the view swaps in 1/this s
var block := 0
var tip := ""  # what's being explained: "row:<id>", "charm:<id>", "you" (a tap shows it, the next tap clears it)
var pending_blow := 0  # two blows: how hard each is, waiting for you to tap who they land on
var blows_left := 0  # ...and how many are still to land
var pending_def := {}  # ...and the box they're from (who each hits: one, cleave, pierce)
var poison := 0  # you lose this at the start of your turn (then 1 less)
var freeze_next := 0  # dice to start your next turn stuck on 1
var steal_next := 0  # rolls taken from your next turn
var seal_next := 0  # boxes sealed for your next turn
var card: Array = []  # {id, def, used, wrote, sealed}
var rolls_left := 0
var rolled := false
var selected := ""
var popups: Array = []  # [enemy place (or -1: you), text, colour, time left]
var sheet := 0.0  # upright: how far the scorecard is drawn up (0 tucked away, 1 all showing)
var sheet_to := 0.0  # where it's sliding to
var sheet_held := false  # a finger is dragging it
var shake := {"you": 0.0}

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
	var args := OS.get_cmdline_args()
	if args.has("--smooth-dice"):  # dev: the dice textures smoothed, to compare
		Die.FILTER = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_load_settings()
	L = Layout.get_layout(_upright_now(), all_in_view)
	get_tree().root.content_scale_size = L.size
	table = TableScript.new()
	add_child(table)
	table.build(L)
	table.settled.connect(_on_settled)
	stage = StageScript.new()
	stage.game = self
	stage.table = table
	add_child(stage)
	# the 3D is drawn at the screen's own resolution; the 2D (the HUD) at the
	# layout's pixels, then blown up square by square over it
	hud_vp = SubViewport.new()
	hud_vp.size = L.size
	hud_vp.transparent_bg = true
	hud_vp.disable_3d = true
	hud_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	hud_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	hud_vp.snap_2d_transforms_to_pixel = true
	hud_vp.snap_2d_vertices_to_pixel = true
	add_child(hud_vp)
	hud = HudScript.new()
	hud.game = self
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_vp.add_child(hud)
	var layer := CanvasLayer.new()
	add_child(layer)
	var view := TextureRect.new()
	view.texture = hud_vp.get_texture()
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(view)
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
	var ai := args.find("--act")
	if ai >= 0 and ai + 1 < args.size():
		start_act = int(args[ai + 1])
	for i in args.size():
		var v: String = args[i + 1] if i + 1 < args.size() else ""
		match args[i]:
			"--upright":
				DisplayServer.window_set_size(Vector2i(648, 1152))
			"--run":
				new_run()
			"--fight":  # a group from the act's 4-7th floors, by number
				new_run()
				_start_fight(Data.ACTS[act].fights[1][int(v)])
			"--boss":  # the act's first boss (--boss2: its second)
				new_run()
				_start_fight(Data.ACTS[act].bosses[0])
			"--boss2":
				new_run()
				_start_fight(Data.ACTS[act].bosses[1])
			"--elite":
				new_run()
				_start_fight(Data.ACTS[act].elites[int(v) if v.is_valid_int() else 0])
			"--enemy":  # one of a kind, alone
				new_run()
				_start_fight([[v, 1]])
			"--selected":  # a box picked on the card (to see who it'd hit)
				selected = v
			"--small":  # SMALL NUMBERS and FIXED AMOUNTS on, for this run only (enemies dealt again)
				small_numbers = true
				Rules.small = true
				fixed_amounts = true
				Rules.fixed = true
				max_hp = Rules.player_hp(Data.PLAYER.hp)
				hp = max_hp
				for k in enemies.size():
					if enemies[k] != null:
						enemies[k] = _new_enemy(enemies[k].kind)
			"--classic":  # SYMBOL DICE off, for this run only (before --fight etc.)
				symbol_mode = false
				Rules.small = small_numbers
			"--big":  # SMALL NUMBERS off, for this run only
				small_numbers = false
				Rules.small = false
			"--fixed":  # FIXED AMOUNTS on, for this run only
				fixed_amounts = true
				Rules.fixed = true
			"--up":  # upgrades: sword,sword (after --fight / --gear: the card dealt again)
				upgraded = Array(v.split(","))
				card.clear()
				for e in Rules.card_for(gear, upgraded, overlays):
					e.used = false
					e.wrote = 0
					card.append(e)
			"--blow":  # two blows' second, waiting (to see it)
				pending_blow = int(v)
			"--expand":
				expanded = int(v)
			"--overlays":  # a,b,c laid on the card (after --fight etc.: the card dealt again)
				for o in v.split(","):
					lay(o)
				card.clear()
				for e in Rules.card_for(gear, upgraded, overlays):
					e.used = false
					e.wrote = 0
					card.append(e)
			"--reward":  # after --fight: what a fight's win offers
				_offer(rewards(v if v in ["fight", "elite", "boss"] else "fight"))
			"--event":  # an event stop: shrine, gambler, traveller, forge, cart, spring
				new_run()
				event = v
				mode = "event"
			"--peek":  # the map open over whatever
				map_peek = true
				map_lines = [PackedVector2Array([Vector2(0.2, 0.9), Vector2(0.25, 0.7), Vector2(0.4, 0.55), Vector2(0.42, 0.35), Vector2(0.5, 0.2)])]
			"--sheet":  # upright: the scorecard drawn up
				sheet = 1.0
				sheet_to = 1.0
			"--all-in-view":  # the VIEW setting's other way (for this run only)
				all_in_view = true
				set_layout(L.upright)
				if not enemies.is_empty():
					look = 0.0
					look_to = 0.0
			"--look":
				look = float(v)
				look_to = look
			"--gear":  # left,right,accessory
				var p := v.split(",")
				gear = {"left": p[0], "right": p[1], "accessory": p[2] if p.size() > 2 else ""}
				_start_fight(Data.ACTS[act].fights[0][0])
			"--extra":  # found dice of any kind: 2,8 (a coin, a d8) (after --fight etc.)
				extra_dice = Array(v.split(",")).map(func(x): return int(x))
				table.set_dice(Rules.dice_for(gear, extra_dice, upgraded))
			"--dice":  # n more d6s, as if found (after --fight etc.)
				extra_dice = []
				for k in int(v):
					extra_dice.append(6)
				table.set_dice(Rules.dice_for(gear, extra_dice, upgraded))
			"--kept":  # the first n dice kept on the shelf (to see it fill up)
				for k in mini(int(v), table.dice.size()):
					table.kept[table.dice[k]] = true
				table.line_up(0.0)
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
				bag = ["axe", "buckler", "tower", "coin"]
				mode = "equip"


# ── The run ────────────────────────────────────────────────────────────────────

func new_run() -> void:
	gear = Data.START_GEAR.duplicate()
	bag = []
	charms = []
	upgraded = []
	extra_dice = []
	picked = ""
	overlays = {}
	max_hp = Rules.player_hp(Data.PLAYER.hp)
	hp = max_hp
	gold = 0
	won = false
	_start_act(start_act)


## An act's map, and which of its bosses waits at the top.
func _start_act(n: int) -> void:
	act = n
	next_act = false
	map_lines = []
	seen_events = []
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	places = RunMap.make(rng)
	boss_pick = rng.randi_range(0, 1)
	at = -1
	mode = "map"


## The boss of this act (its group).
func boss_group() -> Array:
	return Data.ACTS[act].bosses[boss_pick]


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
			var pool: Array = Data.ACTS[act].fights[0 if p.floor < 3 else 1]
			_start_fight(pool.pick_random())
		"elite":
			_start_fight(Data.ACTS[act].elites.pick_random())
		"boss":
			_start_fight(boss_group())
		"shop":
			_open_shop()
		"rest":
			mode = "rest"  # rest, or upgrade something
		"event":
			var left: Array = Data.EVENTS.keys().filter(func(k): return not k in seen_events)
			if left.is_empty():
				left = Data.EVENTS.keys()
			event = left.pick_random()
			seen_events.append(event)
			mode = "event"


# ── A rest stop: rest (heal) or upgrade an item ────────────────────────────────

func rest_heal() -> void:
	if mode != "rest":
		return
	_heal(int(ceil(max_hp * Data.REST)))
	picked = ""
	mode = "equip"


## What could be upgraded: everything held or in the bag with a level to go.
func upgradable() -> Array:
	var all: Array = gear.values().filter(func(g): return g != "") + bag
	var out := []
	for g in all:
		if not g in out and Rules.level(g, upgraded) < Data.PLUS.get(g, []).size():
			out.append(g)
	if symbol_mode:  # the dice themselves
		for g in ["orange_dice", "blue_dice", "green_die"]:
			if Rules.level(g, upgraded) < Data.PLUS[g].size():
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
	var items: Array = class_gear().filter(func(g): return not owned.has(g))
	items.shuffle()
	shop.clear()
	for g in items.slice(0, 2):
		shop.append([g, Data.PRICES.item, false])
	var ovs: Array = Data.OVERLAYS.keys().filter(func(o): return overlays.get(_overlay_key(o), "") != o and _changes_something(o))
	ovs.shuffle()
	for o in ovs.slice(0, 2):
		shop.append([o, Data.PRICES.overlay, false])
	var new_charms: Array = Data.CHARMS.keys().filter(func(c): return not charms.has(c))
	new_charms.shuffle()
	for c in new_charms.slice(0, 2):
		shop.append([c, Data.PRICES.charm, false])
	var can: Array = upgradable()
	if not can.is_empty():
		shop.append(["up:" + can.pick_random(), Data.UPGRADE_PRICE, false])
	shop.append(["die:%d" % Data.DIE_KINDS.pick_random(), Data.PRICES.die, false])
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
		"mend":
			hp = mini(max_hp, hp + Rules.sc(Data.MEND))
		_:
			if s[0].begins_with("die:"):
				extra_dice.append(int(s[0].substr(4)))
			elif s[0].begins_with("up:"):
				upgraded.append(s[0].substr(3))
			elif Data.CHARMS.has(s[0]):
				charms.append(s[0])
				_kick(s[0])
			elif Data.OVERLAYS.has(s[0]):
				lay(s[0])
			else:
				bag.append(s[0])
	s[2] = s[0] != "mend"  # mends can be bought again
	return true


func leave_shop() -> void:
	if mode == "shop":
		picked = ""
		mode = "equip"  # put on what you bought


# ── A fight ────────────────────────────────────────────────────────────────────
# Up to six enemies: places 0 1 2 the front row, 3 4 5 the back row behind
# them. You can only pick an enemy in the front row - the back row once the
# front row is down. A box's damage goes to the one picked (one), the whole
# row you can reach (front), or the one picked and the one behind it (pierce).

## group: [[kind, place], ...]
func _start_fight(group: Array) -> void:
	mode = "fight"
	enemies.clear()
	for i in 6:
		enemies.append(null)
	for g in group:
		var def: Dictionary = Data.ENEMIES[g[0]]
		enemies[g[1]] = _new_enemy(g[0])
	target = -1
	_auto_target()
	card.clear()
	for e in (_symbol_card() if symbol_mode else Rules.card_for(gear, upgraded, overlays)):
		e.used = false
		e.wrote = 0
		card.append(e)
	enchants = {}
	mixed_flip = false
	block = 0
	poison = 0
	freeze_next = 0
	steal_next = 0
	seal_next = 0
	table.set_dice(_symbol_dice() if symbol_mode else (_marked_dice() if marked_mode else Rules.dice_for(gear, extra_dice, upgraded)))
	_new_turn()
	if charms.has("knot"):
		block += Rules.sc(Data.CHARM_NUMBERS.knot)
		_kick("knot")
	look = 1.0  # a fight starts looking at the enemies
	look_to = 1.0
	stage.build()


func _new_enemy(kind: String) -> Dictionary:
	var def: Dictionary = Data.ENEMIES[kind]
	var hp0 := Rules.enemy_hp(int(def.hp))
	return {"kind": kind, "def": def, "hp": hp0, "max_hp": hp0, "block": 0, "grow": 0, "move": 0, "shake": 0.0, "raged": false}


func _new_turn() -> void:
	rolls_left = maxi(1, roll_count() - steal_next)
	steal_next = 0
	rolled = false
	acted = false
	spent.clear()
	selected = ""
	table.highlight([])
	picks = []
	block = enchants.get("iron", 0)  # iron skin: some block each turn
	_gamble_done = false
	table.release_all()
	# what they did to your turn: dice stuck on 1, boxes sealed
	var cold: Array = table.dice.filter(func(d): return d.sides != 20 and not d.read_down)
	cold.shuffle()
	table.freeze(cold.slice(0, freeze_next))
	freeze_next = 0
	for e in card:
		e.sealed = false
	var open: Array = card.filter(func(e): return not e.used)
	open.shuffle()
	for e in open.slice(0, seal_next):
		e.sealed = true
	seal_next = 0
	if poison > 0:  # poisoned: it bites, then wanes
		hp -= poison
		_pop(-1, "-%d" % poison, Color(0.45, 0.7, 0.3))
		shake.you = 0.25
		poison -= 1
		if hp <= 0:
			hp = 0
			mode = "over"
			won = false


func alive(i: int) -> bool:
	return i >= 0 and i < enemies.size() and enemies[i] != null and enemies[i].hp > 0


func any_alive() -> bool:
	for i in 6:
		if alive(i):
			return true
	return false


## The places you can hit now: the front row, or the back row once the front's down.
func reachable_enemies() -> Array:
	var front := [0, 1, 2].filter(func(i): return alive(i))
	return front if not front.is_empty() else [3, 4, 5].filter(func(i): return alive(i))


func pick_target(i: int) -> bool:
	if not i in reachable_enemies():
		return false
	target = i
	return true


func _auto_target() -> void:
	if not target in reachable_enemies():
		var r := reachable_enemies()
		target = r[0] if not r.is_empty() else -1


## Who a box's damage lands on.
func targets_for(def: Dictionary) -> Array:
	_auto_target()
	match def.get("target", "one"):
		"front":
			return reachable_enemies()
		"pierce":
			var out := [target]
			if target < 3 and alive(target + 3):
				out.append(target + 3)
			return out
	return [target] if target >= 0 else []


func intent(i: int) -> Array:
	var moves: Array = moves_of(enemies[i])
	return moves[enemies[i].move % moves.size()]


## An enemy's moves now (its rage ones once it has raged), in the numbers in use.
func moves_of(e: Dictionary) -> Array:
	var list: Array = e.def.rage if e.get("raged", false) else e.def.moves
	return list.map(func(m): return Rules.scale_move(m))


# ── Your turn ──────────────────────────────────────────────────────────────────
# Roll (up to three times a turn, keeping dice on the shelf) and use boxes,
# in any order: a box takes the dice that make it (they go to the shelf,
# spent), so with the rest you can use another - 3 3s and 2 2s: three of a
# kind AND a pair - or roll the rest again (keep a 6, use the 2s as a pair,
# roll the other three for more 6s). END TURN ends it (it ends by itself when
# every die is used, or nothing more can be made and there are no rolls left).

func can_roll() -> bool:
	return mode == "fight" and not busy and rolls_left > 0 and table.state == "idle" and not table.rollable().is_empty()


## The cup tapped: roll (if you can).
func cup() -> void:
	if can_roll():
		roll()


func can_end_turn() -> bool:
	return mode == "fight" and rolled and not busy and table.state == "idle" and pending_blow <= 0


func roll() -> void:
	if not can_roll():
		return
	rolls_left -= 1
	selected = ""
	table.highlight([])
	look_to = 0.0  # watch the throw
	if auto_card:
		sheet_to = 0.0  # the scorecard out of the way
	if not fixed_d6.is_empty():  # tests: no physics
		_set_fixed()
		_on_settled()
		return
	table.roll()


func _set_fixed() -> void:
	var k := 0
	var rolling: Array = table.rollable()
	for d in table.dice:
		if d.sides != 20:
			if d in rolling:
				d.set_meta("fixed", fixed_d6[k % fixed_d6.size()])
			k += 1
		elif d in rolling:
			d.set_meta("fixed", fixed_d20)


func _on_settled() -> void:
	rolled = true
	if auto_card and mode == "fight":
		sheet_to = 1.0  # the dice lined up: the scorecard up to use them
	# the gambler's token: a 6 on the turn's first throw, a roll back
	if charms.has("gambler") and not _gamble_done and rolls_left == roll_count() - 1:
		_gamble_done = true
		if dice_values().has(6):
			rolls_left += 1
			_kick("gambler")
	if rolls_left <= 0:  # the last throw: all of them in one line
		table.final_line_up(fixed_d6.is_empty())


func _value(i: int) -> int:
	var d = table.dice[i]
	if table.frozen.has(d):
		return 1
	if not fixed_d6.is_empty():
		return int(d.get_meta("fixed", 1))
	return d.read_value()


## The dice not yet spent this turn (indices).
func free_dice() -> Array:
	var out := []
	for i in table.dice.size():
		if not i in spent and not table.retired.has(table.dice[i]):
			out.append(i)
	return out


## Every unspent die's number, the d20 too (it counts toward any pattern).
func dice_values() -> Array:
	return free_dice().map(func(i): return _value(i))


## The d20's number (0 if there's none, or it's spent).
func d20() -> int:
	for i in free_dice():
		if table.dice[i].sides == 20:
			return _value(i)
	return 0


## What a box would do with the dice left (-1: its pattern isn't there). The
## whetstone's +2 on the pair row counts.
func preview(entry: Dictionary) -> int:
	if entry.get("sealed", false):
		return -1
	if symbol_mode and entry.def.effect == "symbol":
		if entry.id == "one":  # a die with something on it, to use on its own
			return 0 if free_dice().any(func(i): return _sym_total(die_symbols(i)) > 0) else -1
		var o := sym_outcome(entry)
		return o.amount if not o.is_empty() else -1
	if symbol_mode and entry.def.has("d20"):
		var v := d20()
		return Data.SYM_D20[v][0 if entry.def.d20 == "hit" else 1] if v >= 19 else -1
	if marked_mode and not entry.def.get("empty", false):
		var mo := marked_outcome(entry)
		return -1 if mo.is_empty() else (mo.damage if mo.damage > 0 else mo.block)
	var n := Rules.amount(entry.def, dice_values(), d20())
	if n >= 0 and entry.id == "pair" and charms.has("whetstone"):
		n += Rules.sc(Data.CHARM_NUMBERS.whetstone)
	return n


# ── Marked dice (a mode) ───────────────────────────────────────────────────────

## The dice for MARKED DICE: your usual ones, the d6s made the five marked
## dice (each its own colour and layout).
func _marked_dice() -> Array:
	var out: Array = Rules.dice_for(gear, extra_dice, upgraded)
	var k := 0
	for i in out.size():
		if out[i][0] == 6 and k < Data.MARKED_DICE.size():
			var md: Dictionary = Data.MARKED_DICE[k]
			out[i] = [6, md.color, {"kind": "marked", "marks": md.marks, "star": md.star, "name": md.name}]
			k += 1
	return out


## A die's mark as it lies ("sword", "shield", "star", "blank"; "" if it's
## not a marked die).
func die_mark(i: int) -> String:
	var sym: Dictionary = table.dice[i].get_meta("sym", {})
	if sym.get("kind", "") != "marked":
		return ""
	return sym.marks[clampi(_value(i), 1, 6) - 1]


## What a row does with the dice it'd use (its pattern from their numbers):
## its swords' numbers hit, its shields' block, each star does its die's
## special - {damage, block, stars: [[special, number]], dice}; {} if its
## pattern isn't there.
func marked_outcome(e: Dictionary) -> Dictionary:
	if Rules.amount(e.def, dice_values(), d20()) < 0:
		return {}
	var used: Array = Rules.used(e.def.need, dice_values(), d20())
	var idx: Array = _dice_for(used, e.def.need)
	var sw := 0
	var sh := 0
	var other := 0
	var stars := []
	for i in idx:
		var v := _value(i)
		match die_mark(i):
			"sword":
				sw += v
			"shield":
				sh += v
			"star":
				stars.append([table.dice[i].get_meta("sym").star, v])
			"blank":
				pass
			_:  # a die that isn't marked (the d20, an extra): it counts the row's own way
				other += v
	if e.def.effect == "block":
		sh += other
	elif e.def.effect == "damage":
		sw += other
	return {"damage": Rules.sc(sw) if sw > 0 else 0, "block": Rules.sc(sh) if sh > 0 else 0, "stars": stars, "dice": idx}


func _use_marked(e: Dictionary, at: int) -> void:
	var o := marked_outcome(e)
	if o.is_empty():
		return
	e.used = not e.def.get("always", false)
	e.wrote = o.damage + o.block
	selected = ""
	table.highlight([])
	sheet_to = 0.0
	acted = true
	if at >= 0 and at in reachable_enemies():
		target = at
	var hit_any: bool = o.damage > 0 or o.stars.any(func(s): return s[0] in ["boost", "cleave", "stun"])
	if hit_any:
		_auto_target()
	if o.damage > 0:
		for t in targets_for(e.def):
			hit_enemy(t, o.damage)
			_stun(t, e.def)
	if o.block > 0:
		block += o.block
		_pop(-1, "+%d" % o.block, Color(0.55, 0.7, 0.85))
	for s in o.stars:  # each star: its die's special
		var n := Rules.sc(int(s[1]))
		match s[0]:
			"heal":
				_heal(n)
			"stun":
				if target >= 0:
					_stun(target, {"stun": true})
			"cleave":
				for k in reachable_enemies():
					if k != target:
						hit_enemy(k, n)
						break
			"boost":
				if target >= 0 and alive(target):
					hit_enemy(target, n)
			"guard":
				block += n * 2
				_pop(-1, "+%d" % (n * 2), Color(0.55, 0.7, 0.85))
		if mode != "fight":
			return
	if mode != "fight":
		return
	spent.append_array(o.dice)
	table.spend(o.dice)
	if card.all(func(x): return x.used or x.def.get("always", false)):
		for x in card:
			x.used = false
			x.wrote = 0
	_after_box()


## The DICE button: marked, symbols, classic in turn (the next fight deals
## its dice and card).
func cycle_dice() -> void:
	var at := Data.DICE_MODES.find(dice_mode())
	var next: String = Data.DICE_MODES[(at + 1) % Data.DICE_MODES.size()]
	symbol_mode = next == "symbols"
	marked_mode = next == "marked"
	Rules.small = small_numbers or symbol_mode
	_save_settings()


func dice_mode() -> String:
	return "symbols" if symbol_mode else ("marked" if marked_mode else "classic")


# ── Symbol dice (a mode) ───────────────────────────────────────────────────────

## Throws a turn: two with symbol dice (one reroll), else three; more from
## what you hold.
func roll_count() -> int:
	return (Data.SYM_ROLLS if symbol_mode else Data.PLAYER.rolls) + count_of("rolls")


## The symbol mode card: a slot for each pattern (none crossed out), what's
## laid on them, the special rows along the bottom, the d20's two.
func _symbol_card(ov_map := {}) -> Array:
	var ovs: Dictionary = ov_map if not ov_map.is_empty() else overlays
	var out := []
	for id in Data.SYM_ROWS:
		var start: Dictionary = Data.SYM_START.get(id, {})
		var d := {"name": start.get("name", "-"), "need": id, "effect": "symbol", "mult": 0.0, "add": Data.SYM_BONUS[id], "always": true}
		if start.is_empty():
			d.empty = true
		if start.get("stun", false):
			d.stun = true
		var ov: String = ovs.get(id, "")
		if ov != "" and Data.OVERLAYS.has(ov):
			var o: Dictionary = Data.OVERLAYS[ov]
			if d.get("empty", false):
				d.erase("empty")
				d.name = o.name
			d = Rules.overlaid(d, o)
			if o.has("enchant"):
				d.enchant = o.enchant
				d.name = o.name
				d.erase("always")
		out.append({"id": id, "def": d, "item": "", "overlay": ov, "side": "left" if id in Data.SYM_LEFT else "right", "used": false, "wrote": 0})
	for key in ovs:  # special rows the overlay cards add
		var o2: Dictionary = Data.OVERLAYS.get(ovs[key], {})
		if o2.has("adds"):
			out.append({"id": key, "def": o2.adds.duplicate(true), "item": "", "overlay": ovs[key], "side": "bottom", "used": false, "wrote": 0})
	for slot in gear:  # the d20's rows: a big hit, a big heal
		if gear[slot] != "" and int(Rules.item(gear[slot], upgraded).get("add_die", 0)) == 20:
			out.append({"id": "smite", "def": {"name": "Smite", "need": "d20_top", "effect": "damage", "mult": 0.0, "add": 0, "d20": "hit", "always": true}, "item": gear[slot], "overlay": "", "side": "bottom", "used": false, "wrote": 0})
			out.append({"id": "prayer", "def": {"name": "Prayer", "need": "d20_top", "effect": "heal", "mult": 0.0, "add": 0, "d20": "heal", "always": true}, "item": gear[slot], "overlay": "", "side": "bottom", "used": false, "wrote": 0})
			break
	return out


func _faces_with(base: Array, changes: Dictionary) -> Array:
	var f := base.duplicate()
	for k in changes:
		f[int(k) - 1] = changes[k]
	return f


## The symbol mode dice: the weapon's orange, the shield's blue (found dice
## join them in turn), the green chance die, then the talisman's d20.
func _symbol_dice() -> Array:
	var od := Rules.item("orange_dice", upgraded)
	var bd := Rules.item("blue_dice", upgraded)
	var gd := Rules.item("green_die", upgraded)
	var n_o := 2 + int(od.get("more", 0))
	var n_b := 2 + int(bd.get("more", 0))
	for k in extra_dice.size():
		if k % 2 == 0:
			n_o += 1
		else:
			n_b += 1
	var out := []
	for k in n_o:
		out.append([6, Data.SYM_COLORS.atk, {"kind": "atk", "faces": _faces_with(Data.SYM_FACES, od.get("faces", {}))}])
	for k in n_b:
		out.append([6, Data.SYM_COLORS.def, {"kind": "def", "faces": _faces_with(Data.SYM_FACES, bd.get("faces", {}))}])
	out.append([6, Data.SYM_COLORS.wild, {"kind": "wild", "faces": _faces_with(Data.WILD_FACES, gd.get("wild", {}))}])
	for slot in gear:
		if gear[slot] != "":
			var it := Rules.item(gear[slot], upgraded)
			if it.has("add_die"):
				out.append([int(it.add_die), it.color])
	return out


## Die i's symbols, as it lies: {sword, shield, heart}.
func die_symbols(i: int) -> Dictionary:
	var out := {"sword": 0, "shield": 0, "heart": 0}
	var sym: Dictionary = table.dice[i].get_meta("sym", {})
	if sym.is_empty():
		return out
	var face = sym.faces[clampi(_value(i), 1, 6) - 1]
	match sym.kind:
		"atk":
			out.sword = int(face)
		"def":
			out.shield = int(face)
		"wild":
			if str(face) != "":
				out[str(face)] = 1
	return out


func _sym_total(s: Dictionary) -> int:
	return s.sword + s.shield + s.heart


## What a symbol slot does with the dice there now: {type (damage, block,
## enchant), amount, dice, hearts, mixed}, or {} if its pattern isn't there.
func sym_outcome(e: Dictionary, with_dice: Array = []) -> Dictionary:
	var d: Dictionary = e.def
	if d.get("empty", false) or e.get("sealed", false) or (d.has("enchant") and e.used) or e.id == "one":
		return {}
	var idx: Array = with_dice
	if with_dice.is_empty():  # the dice it'd take by itself
		if Rules.base(d.need, dice_values(), d20()) < 0:
			return {}
		idx = _dice_for(Rules.used(d.need, dice_values(), d20()), d.need)
	else:  # the dice tapped for it: they must make its pattern, all of them
		var vals: Array = with_dice.map(func(i): return _value(i))
		if Rules.base(d.need, vals, 0) < 0 or Rules.used(d.need, vals, 0).size() != with_dice.size():
			return {}
	if idx.is_empty():
		return {}
	if d.has("enchant"):
		return {"type": "enchant", "amount": 0, "dice": idx, "hearts": 0, "mixed": false}
	var sw := 0
	var sh := 0
	var he := 0
	var a := 0
	var b := 0
	for i in idx:
		var s := die_symbols(i)
		sw += s.sword
		sh += s.shield
		he += s.heart
		var kind: String = table.dice[i].get_meta("sym", {}).get("kind", "")
		if kind == "atk":
			a += 1
		elif kind == "def":
			b += 1
	var type := "damage"
	if b > 0 and a == 0:
		type = "block"
	elif a > 0 and b > 0:
		type = "block" if mixed_flip else "damage"
	elif a == 0 and b == 0 and sh > sw:
		type = "block"
	var amount: int = sw + sh + int(d.add) + (int(enchants.get("whet", 0)) if type == "damage" else 0)
	return {"type": type, "amount": amount, "dice": idx, "hearts": he, "mixed": a > 0 and b > 0}


## What a row will do: damage, block, heal (or enchant) - for a symbol slot,
## as its dice lie now.
func box_effect(entry: Dictionary) -> String:
	if entry.is_empty():
		return ""
	if symbol_mode and entry.def.effect == "symbol":
		var o := sym_outcome(entry, picks if entry.id == selected and picks.size() >= dice_needed(entry) else [])
		return o.type if not o.is_empty() else "damage"
	if marked_mode and rolled:
		var mo := marked_outcome(entry)
		if not mo.is_empty():
			return "damage" if mo.damage > 0 else ("block" if mo.block > 0 else ("heal" if mo.stars.any(func(s): return s[0] == "heal") else "damage"))
	return entry.def.effect


func _use_symbol(e: Dictionary, at: int) -> void:
	var o := sym_outcome(e, picks if e.id == selected else [])
	picks = []
	if o.is_empty():
		return
	selected = ""
	table.highlight([])
	sheet_to = 0.0
	acted = true
	e.wrote = o.amount
	match o.type:
		"enchant":  # once a fight, then on till it ends
			enchants[e.def.enchant] = enchants.get(e.def.enchant, 0) + 1
			e.used = true
			_pop(-1, e.def.name.to_upper(), Pal.GOLD)
		"damage":
			var d: Dictionary = e.def.duplicate()
			d.effect = "damage"
			if at >= 0 and at in reachable_enemies():
				target = at
			_auto_target()
			for t in targets_for(d):
				hit_enemy(t, o.amount)
				_stun(t, d)
		"block":
			block += o.amount
			_pop(-1, "+%d" % o.amount, Color(0.55, 0.7, 0.85))
	if o.hearts > 0:
		_heal(o.hearts)
	if o.mixed:
		mixed_flip = not mixed_flip
	if mode != "fight":
		return
	spent.append_array(o.dice)
	table.spend(o.dice)
	_after_box()


## The d20 on 19 or 20: the big hit or the big heal, then it's spent for the fight.
func _use_d20(e: Dictionary, at: int) -> void:
	var v := d20()
	if v < 19:
		return
	var n: int = Data.SYM_D20[v][0 if e.def.d20 == "hit" else 1]
	selected = ""
	table.highlight([])
	acted = true
	if e.def.d20 == "hit":
		if at >= 0 and at in reachable_enemies():
			target = at
		_auto_target()
		if target >= 0:
			hit_enemy(target, n)
	else:
		_heal(n)
	for i in free_dice():
		if table.dice[i].sides == 20:
			table.retire(table.dice[i])
			break
	if mode == "fight":
		_after_box()


## BASIC: one die used on its own - its swords hit (tap who), its shields
## block, its heart heals. False if it has nothing on it (or can't be used).
func use_die(i: int) -> bool:
	if not symbol_mode or mode != "fight" or busy or not rolled or table.state != "idle" or pending_blow > 0:
		return false
	if not i in free_dice():
		return false
	var s := die_symbols(i)
	if _sym_total(s) == 0:
		return false
	selected = ""
	table.highlight([])
	acted = true
	spent.append(i)
	table.spend([i])
	if s.shield > 0:
		block += s.shield
		_pop(-1, "+%d" % s.shield, Color(0.55, 0.7, 0.85))
	if s.heart > 0:
		_heal(s.heart)
	if s.sword > 0:  # tap the enemy it hits
		pending_blow = s.sword + enchants.get("whet", 0)
		blows_left = 1
		pending_def = {"target": "one"}
	_after_box()
	return true


func toggle_keep(d) -> void:
	if mode == "fight" and rolled and rolls_left > 0 and not busy and not table.spent.has(d) and not table.frozen.has(d):
		table.toggle_keep(d)


## A box tapped: the first tap picks it, the same one again uses it (if the
## dice left make its pattern).
## by_hand (a finger on the card): an attack is aimed by tapping an enemy, so
## tapping its row again just lets it go. (Scripted, the second tap uses it
## on the one picked.)
func tap_box(id: String, by_hand := false) -> void:
	if mode == "fight" and (not rolled or busy):  # nothing to use it with: just say what it does
		tip = "" if tip == "row:" + id else "row:" + id
		return
	if mode != "fight" or busy or not rolled or table.state != "idle" or pending_blow > 0:
		return
	var entry := _entry(id)
	if entry.is_empty() or entry.used or preview(entry) < 0:
		return
	if symbol_mode and by_hand:  # symbol dice: pick the row, then tap its dice (tapped again: let go)
		picks = []
		table.highlight([])
		selected = "" if selected == id else id
		return
	if selected != id:
		selected = id
		table.highlight(box_dice(entry))  # the dice it would use hop up
		return
	if id == "one":  # BASIC: tapped again, let go (a die's tapped to use one)
		selected = ""
		table.highlight([])
		return
	if by_hand and box_effect(entry) == "damage":  # an attack: tap who it hits
		selected = ""
		table.highlight([])
		return
	use_box(id)


## An enemy tapped with an attack picked on the card: that attack, at it.
## False if nothing was picked to hit it with.
func strike(i: int) -> bool:
	if mode != "fight" or busy or selected == "" or pending_blow > 0 or not i in reachable_enemies():
		return false
	var entry := _entry(selected)
	if entry.is_empty() or box_effect(entry) != "damage" or preview(entry) < 0:
		return false
	if symbol_mode and not aiming():  # its dice not all tapped yet
		return false
	target = i
	use_box(selected, i)
	return true


## How many dice a row takes (symbol dice: tapped one by one).
func dice_needed(entry: Dictionary) -> int:
	var need: String = entry.def.need
	if need.begins_with("set:"):
		return need.substr(4).split(",").size()
	return int(Rules.PATTERN_DICE.get(need, 1))


## Symbol dice: the row picked has all its dice tapped and is an attack -
## waiting for an enemy to be tapped.
func aiming() -> bool:
	if not symbol_mode or selected == "" or picks.is_empty():
		return false
	var entry := _entry(selected)
	return picks.size() >= dice_needed(entry) and box_effect(entry) == "damage"


## Symbol dice: a die tapped with a row picked - BASIC uses it there and then;
## else it's added to (or taken from) the row's dice, and once there are
## enough: block / heal / enchant at once, a hit waits for an enemy tap. Dice
## that don't make the row's pattern drop back. False if it wasn't taken.
func pick_die(i: int) -> bool:
	if not symbol_mode or selected == "" or mode != "fight" or busy or not rolled or table.state != "idle" or pending_blow > 0:
		return false
	if not i in free_dice():
		return false
	if selected == "one":
		return use_die(i)
	var entry := _entry(selected)
	if entry.is_empty():
		return false
	if i in picks:
		picks.erase(i)
	elif picks.size() < dice_needed(entry):
		picks.append(i)
	else:
		return false
	table.highlight(picks)
	if picks.size() < dice_needed(entry):
		return true
	var o := sym_outcome(entry, picks) if entry.def.effect == "symbol" else {}
	if entry.def.has("d20"):
		if table.dice[picks[0]].sides != 20 or d20() < 19:
			picks = []
			table.highlight([])
			return true
		if entry.def.effect == "heal":
			use_box(selected)
		return true  # the hit: tap who
	if o.is_empty():  # not its pattern: they drop back
		picks = []
		table.highlight([])
		return true
	if o.type != "damage":
		use_box(selected)
	return true


## The dice a box would use now (indices), or none if its pattern isn't there.
func box_dice(entry: Dictionary) -> Array:
	if entry.is_empty() or entry.used or preview(entry) < 0:
		return []
	return _dice_for(Rules.used(entry.def.need, dice_values(), d20()), entry.def.need)


func _entry(id: String) -> Dictionary:
	for e in card:
		if e.id == id:
			return e
	return {}


## Which dice make up these numbers: the d20 for its own patterns, otherwise
## the first unspent die showing each number (the d20 last).
func _dice_for(values: Array, need: String) -> Array:
	var free := free_dice()
	if need in ["twenty", "d20", "d20_top"]:
		return free.filter(func(i): return table.dice[i].sides == 20).slice(0, 1)
	free.sort_custom(func(a, b): return table.dice[a].sides != 20 and table.dice[b].sides == 20)
	var out := []
	for v in values:
		for i in free:
			if not i in out and _value(i) == v:
				out.append(i)
				break
	return out


func use_box(id: String, at := -1) -> void:
	var e := _entry(id)
	var n := preview(e)
	if n < 0:
		return
	if symbol_mode and e.def.effect == "symbol":
		_use_symbol(e, at)
		return
	if symbol_mode and e.def.has("d20"):
		picks = []
		_use_d20(e, at)
		return
	if marked_mode and not e.def.get("empty", false):
		_use_marked(e, at)
		return
	var used: Array = Rules.used(e.def.need, dice_values(), d20())
	var dice: Array = _dice_for(used, e.def.need)
	e.used = not e.def.get("always", false)  # an always box stays, ready to use again
	e.wrote = n
	selected = ""
	table.highlight([])
	sheet_to = 0.0
	acted = true
	if n > 0:
		if id == "pair" and charms.has("whetstone"):
			_kick("whetstone")
		match e.def.effect:
			"damage":
				var split: Array = Rules.blows(e.def, dice_values(), d20()) if e.def.get("split", false) else [n]
				if split.size() > 1:  # two blows: each tapped onto an enemy (the same one twice, or two)
					pending_blow = split[0]
					blows_left = split.size()
					pending_def = e.def
				elif e.def.get("spill", false):  # all on one; what's left over goes on to the next
					_auto_target()
					_spill(target, n)
				else:
					for t in targets_for(e.def):
						hit_enemy(t, n)
						_stun(t, e.def)
				if mode != "fight":  # thorns: you fell
					return
			"block":
				block += n
				_pop(-1, "+%d" % n, Color(0.55, 0.7, 0.85))
			"heal":
				_heal(n)
		for k in e.def.get("also", {}):  # what else it does
			var m: int = int(e.def.also[k])
			match k:
				"block":
					block += Rules.sc(m)
					_pop(-1, "+%d" % Rules.sc(m), Color(0.55, 0.7, 0.85))
				"heal":
					_heal(Rules.sc(m))
				"damage":
					_auto_target()
					if target >= 0:
						hit_enemy(target, Rules.sc(m))
		if mode != "fight":
			return
		_passives(used)
	spent.append_array(dice)
	table.spend(dice)
	if card.all(func(x): return x.used or x.def.get("always", false)):  # a full card: fresh again
		for x in card:
			x.used = false
			x.wrote = 0
	if pending_blow > 0 and at >= 0:  # the enemy tapped to use it takes the first blow
		land_blow(at)
		return
	_after_box()


## Two blows' second: where it lands (a reachable enemy; else the picked one).
func land_blow(i: int) -> void:
	if pending_blow <= 0 or not i in reachable_enemies():
		return
	var n := pending_blow
	blows_left -= 1
	if blows_left <= 0:
		pending_blow = 0
	target = i
	for t in targets_for(pending_def):  # the one tapped (and, piercing, the one behind)
		hit_enemy(t, n)
		_stun(t, pending_def)
	if mode == "fight":
		_after_box()


## A STUN box: who it hit (still standing) skips its next turn.
func _stun(i: int, def: Dictionary) -> void:
	if def.get("stun", false) and alive(i):
		enemies[i].stunned = true
		_pop(i, "STUN", Color(0.9, 0.75, 0.2))


## TRAMPLE: all on one; once it's dead, what's left goes on to the next one
## (front row first), and on.
func _spill(i: int, n: int) -> void:
	var left := n
	while left > 0 and i >= 0:
		var need: int = enemies[i].hp + enemies[i].block
		hit_enemy(i, left)
		left -= need
		if alive(i) or mode != "fight":
			return
		var r := reachable_enemies()
		i = r[0] if not r.is_empty() else -1


## After a box: the fight won, or the turn over when there's nothing left to do.
func _after_box() -> void:
	if not any_alive():
		pending_blow = 0
		blows_left = 0
		_enemy_down()
		return
	_auto_target()
	if pending_blow > 0:  # waiting for the second blow's target
		return
	var stuck: bool = not card.any(func(x): return not x.used and preview(x) >= 0) and not can_roll()
	if free_dice().is_empty() or stuck:  # every die used, or nothing more to make and no rolls left
		end_turn()


## What charms and the herb pouch do after a box that did something, with
## the dice it used.
func _passives(used: Array) -> void:
	var high := used.filter(func(v): return v >= 5).size()
	if charms.has("mending") and high > 0:
		_heal(high * Rules.sc(Data.CHARM_NUMBERS.mending))
		_kick("mending")
	if count_of("heal_high") > 0 and high > 0:
		_heal(high * Rules.sc(count_of("heal_high")))
	var ones := used.filter(func(v): return v == 1).size()
	if charms.has("iron_ring") and ones > 0:
		block += ones * Rules.sc(Data.CHARM_NUMBERS.iron_ring)
		_kick("iron_ring")
	if charms.has("snake_eyes") and dice_values().filter(func(v): return v == 1).size() >= 2:
		_auto_target()
		if target >= 0:
			hit_enemy(target, Rules.sc(Data.CHARM_NUMBERS.snake_eyes))
		_kick("snake_eyes")


func _heal(n: int) -> void:
	var before := hp
	hp = mini(max_hp, hp + n)
	if hp > before:
		_pop(-1, "+%d" % (hp - before), Color(0.5, 0.8, 0.45))


func _kick(charm: String) -> void:
	charm_kick[charm] = 0.4


func hit_enemy(i: int, n: int) -> void:
	if not alive(i):
		return
	var e: Dictionary = enemies[i]
	var soak := mini(e.block, n)
	e.block -= soak
	e.hp = maxi(0, e.hp - (n - soak))
	e.shake = 0.25
	anims.append(["slash", i, ANIM_TIME])
	_pop(i, "-%d" % (n - soak), Pal.RED if n > soak else Color(0.55, 0.7, 0.85))
	if e.def.has("thorns") and n > 0:  # thorns: it hurts to hit
		hp = maxi(0, hp - Rules.sc(int(e.def.thorns)))
		shake.you = 0.2
		_pop(-1, "-%d" % Rules.sc(int(e.def.thorns)), Pal.RED)
		if hp <= 0:
			mode = "over"
			won = false
	if e.def.has("rage") and not e.raged and e.hp > 0 and e.hp * 2 <= int(e.max_hp):  # at half health: it rages
		e.raged = true
		e.move = 0
		e.shake = 0.6
		_pop(i, "RAGE", Pal.RED)


func end_turn() -> void:
	if not can_end_turn():
		return
	_enemy_turn()


## A turn spent on the card instead of the dice: before you roll, with
## boxes crossed out, END TURN reads REFRESH (Martin: "use up a full turn to
## refresh them").
func can_refresh() -> bool:
	return not symbol_mode and mode == "fight" and not busy and not rolled and not acted and table.state == "idle" 		and card.any(func(x): return x.used)


## Every box back, and the turn is over.
func refresh_card() -> void:
	if not can_refresh():
		return
	for x in card:
		x.used = false
		x.wrote = 0
	_pop(-1, "FRESH CARD", Pal.INK)
	_enemy_turn()


# ── The enemies' turn ──────────────────────────────────────────────────────────

func _enemy_turn() -> void:
	busy = true
	selected = ""
	for i in 6:  # their blocks (and shields) from last time are gone
		if alive(i):
			enemies[i].block = 0
			enemies[i].erase("fresh")
	for i in 6:
		if not alive(i) or enemies[i].has("fresh"):  # just summoned: it waits a turn
			continue
		if enemies[i].get("stunned", false):  # stunned: it skips this turn (its move waits)
			enemies[i].stunned = false
			enemies[i].shake = 0.3
			continue
		if fixed_d6.is_empty():
			await get_tree().create_timer(ENEMY_BEAT).timeout
			if mode != "fight":
				return
		var e: Dictionary = enemies[i]
		var m := intent(i)
		e.move += 1
		match m[0]:
			"attack":
				for k in (m[2] if m.size() > 2 else 1):
					anims.append(["lunge", i, ANIM_TIME])
					if fixed_d6.is_empty():
						await get_tree().create_timer(ANIM_TIME * 0.5).timeout  # the blow lands mid-lunge
						if mode != "fight":
							return
					anims.append(["claw", -1, ANIM_TIME])
					var n: int = m[1] + e.grow
					var soak := mini(block, n)
					block -= soak
					hp -= n - soak
					if n - soak > 0:
						shake.you = 0.25
					_pop(-1, "-%d" % (n - soak), Pal.RED)
					e.shake = 0.2
					if hp <= 0:
						break
			"block":
				e.block += m[1]
			"grow":
				e.grow += m[1]
			"heal":  # the most hurt of them
				var best := -1
				for j in 6:
					if alive(j) and enemies[j].max_hp - enemies[j].hp > (enemies[best].max_hp - enemies[best].hp if best >= 0 else 0):
						best = j
				if best >= 0:
					var f: Dictionary = enemies[best]
					var got: int = mini(m[1], int(f.max_hp) - f.hp)
					f.hp += got
					_pop(best, "+%d" % got, Color(0.5, 0.8, 0.45))
			"rally":
				for j in 6:
					if alive(j) and j != i:
						enemies[j].grow += m[1]
						_pop(j, "+%d" % m[1], Color(0.6, 0.4, 0.7))
			"shield":
				for j in 6:
					if alive(j) and j != i:
						enemies[j].block += m[1]
			"summon":
				_summon(m[1])
			"poison":
				poison += m[1]
				shake.you = 0.2
			"freeze":
				freeze_next += m[1]
			"steal":
				steal_next += m[1]
			"seal":
				seal_next += m[1]
			"flee":  # off with your gold
				var took: int = mini(gold, m[1])
				gold -= took
				_pop(i, "-%d GOLD" % took, Pal.GOLD)
				e.hp = 0
				e.fled = true
		if hp <= 0:
			break
	busy = false
	if hp <= 0:
		hp = 0
		mode = "over"
		won = false
		return
	if not any_alive():  # the last of them ran off
		_enemy_down()
		return
	_auto_target()
	_new_turn()


## A new one at the table: the first empty place, the front row first.
func _summon(kind: String) -> void:
	for j in [0, 1, 2, 3, 4, 5]:
		if not alive(j):
			enemies[j] = _new_enemy(kind)
			enemies[j].fresh = true
			stage.build()
			_pop(j, "!", Pal.RED)
			return


func _enemy_down() -> void:
	var boss := place_kind() == "boss"
	if at < 0 or (boss and act >= Data.ACTS.size() - 1):  # the last boss: the run is won
		mode = "over"
		won = true
		return
	next_act = boss
	var elite := place_kind() == "elite"
	var got: int = Data.GOLD.elite if elite else Data.GOLD.fight
	got += randi_range(0, Data.GOLD.spread)
	gold += got
	_pop(-1, "+%d GOLD" % got, Pal.GOLD)
	_offer(rewards("boss" if boss else ("elite" if elite else "fight")))



## What's on offer after a fight (three): a fight's, overlay cards; an
## elite's, two charms and an overlay (now and then a weapon or shield
## instead); a boss's, a piece of equipment, a die and a charm.
func rewards(kind: String) -> Array:
	var owned: Array = bag + gear.values() + charms
	var new_charms: Array = Data.CHARMS.keys().filter(func(c): return not charms.has(c))
	new_charms.shuffle()
	var gear_left: Array = class_gear().filter(func(g): return not owned.has(g))
	gear_left.shuffle()
	var ovs: Array = Data.OVERLAYS.keys().filter(func(o): return overlays.get(_overlay_key(o), "") != o and _changes_something(o))
	ovs.shuffle()
	var out := []
	match kind:
		"boss":
			out.append_array(gear_left.slice(0, 1))
			out.append("die:%d" % Data.DIE_KINDS.pick_random())
			out.append_array(new_charms.slice(0, 1))
		"elite":
			out.append_array(new_charms.slice(0, 2))
			var arms: Array = gear_left.filter(func(g): return Data.GEAR[g].slot != "accessory")
			if not arms.is_empty() and randf() < Data.ELITE_WEAPON:
				out.append(arms[0])
		_:
			pass
	for o in ovs:  # topped up with overlay cards
		if out.size() >= 3:
			break
		out.append(o)
	return out.slice(0, 3)


## Finds on offer: the scorecard drawn up (upright) and the view down, so
## each can be tried on it.
func _offer(list: Array) -> void:
	finds = list
	reward_pick = ""
	mode = "reward"
	sheet_to = 1.0
	look_to = 0.0


## The find tapped: once, it's laid on the scorecard to see; again, taken.
func pick_find(find: String) -> void:
	if mode != "reward" or not find in finds:
		return
	if reward_pick == find:
		take(find)
	else:
		reward_pick = find


## The scorecard as it would be with something: an overlay card laid on, a
## piece of equipment held (in its slot), an upgrade ("up:sword") made; ""
## or anything else: as what you hold makes it now.
func preview_card(find: String) -> Array:
	var g := gear.duplicate()
	var ov := overlays.duplicate()
	var up := upgraded.duplicate()
	if find.begins_with("up:"):
		up.append(find.substr(3))
	elif Data.OVERLAYS.has(find):
		ov[_overlay_key(find)] = find
	elif Data.GEAR.has(find):
		match Data.GEAR[find].slot:
			"weapon", "hand":
				g.right = find
			"shield":
				g.left = find
			"accessory":
				g.accessory = find
			"two":
				g.right = find
				g.left = ""
	var out := _symbol_card(ov) if symbol_mode else Rules.card_for(g, up, ov)
	for e in out:
		var was := _entry(e.id)
		e.used = was.get("used", false)
		e.wrote = was.get("wrote", 0)
	return out


## The equipment the class can hold.
func class_gear() -> Array:
	var holds: Array = Data.CLASSES.fighter.holds if not symbol_mode else ["accessory"]  # (symbol dice: weapons and shields wait)
	return Data.GEAR.keys().filter(func(g): return Data.GEAR[g].slot in holds)


## Whether an overlay card would change its row as you are (Sweeping on a
## row that already hits the front row wouldn't).
func _changes_something(o: String) -> bool:
	var ov: Dictionary = Data.OVERLAYS[o]
	if ov.get("symbol", false) != symbol_mode and ov.has("enchant"):  # enchantments: symbol dice only
		return false
	if symbol_mode:
		return ov.get("row", "") != "any" and (ov.has("adds") or ov.get("row", "") in Data.SYM_ROWS)
	if ov.has("adds"):
		return true
	var now: Array = Rules.card_for(gear, upgraded, overlays).filter(func(e): return e.id == ov.row)
	if now.is_empty():
		return true
	var d: Dictionary = now[0].def
	return int(ov.get("add", 0)) != 0 or float(ov.get("mult", 0.0)) != 0.0 or ov.has("also") or ov.get("target", d.get("target", "one")) != d.get("target", "one") \
		or (ov.get("stun", false) and not d.get("stun", false)) or (ov.get("spill", false) and not d.get("spill", false))


## Where an overlay card goes: its row, or (a special row) its own place.
func _overlay_key(o: String) -> String:
	return o if Data.OVERLAYS[o].has("adds") else Data.OVERLAYS[o].row


## An overlay card laid on the scorecard (over whatever was on its row).
func lay(o: String) -> void:
	overlays[_overlay_key(o)] = o


## A find taken: equipment into the bag (then the equip screen), a die for
## the run, a charm, an overlay card onto the scorecard; then the map.
func take(find: String) -> void:
	if mode != "reward" or not find in finds:
		return
	picked = ""
	reward_pick = ""
	sheet_to = 0.0
	if find.begins_with("die:"):
		extra_dice.append(int(find.substr(4)))
	elif Data.CHARMS.has(find):
		charms.append(find)
		_kick(find)
	elif Data.OVERLAYS.has(find):
		lay(find)
	else:
		bag.append(find)
		mode = "equip"
		return
	mode = "equip"
	done_equipping()


# ── An event stop ──────────────────────────────────────────────────────────────

func can_choose(k: int) -> bool:
	var ch: Array = Data.EVENTS[event].choices
	return mode == "event" and k >= 0 and k < ch.size() and gold >= int(ch[k].get("need_gold", 0))


## A choice made at an event: what it does, then the map (or a fight, or
## overlay cards to pick from).
func choose(k: int) -> void:
	if not can_choose(k):
		return
	mode = "map"
	_do(Data.EVENTS[event].choices[k].do)


func _do(list: Array) -> void:
	for d in list:
		match d[0]:
			"gold":
				gold = maxi(0, gold + int(d[1]))
			"hp":
				if d[1] > 0:
					_heal(Rules.sc(int(d[1])))
				else:
					hp = maxi(1, hp - Rules.sc(-int(d[1])))
			"max_hp":
				max_hp += Rules.sc(int(d[1]))
				hp += Rules.sc(int(d[1]))
			"charm":
				var new_charms: Array = Data.CHARMS.keys().filter(func(c): return not charms.has(c))
				if not new_charms.is_empty():
					charms.append(new_charms.pick_random())
			"upgrade":
				var can: Array = upgradable()
				if not can.is_empty():
					upgraded.append(can.pick_random())
			"overlay":
				_offer(rewards("fight"))
			"fight":
				_start_fight(Data.ACTS[act].fights[0].pick_random())
			"chance":
				_do(d[2] if randf() < float(d[1]) else d[3])


## The equip screen done: back to the map.
func done_equipping() -> void:
	if mode != "equip":
		return
	mode = "map"
	if next_act:  # on to the next act, healed
		hp = max_hp
		_start_act(act + 1)


## Put a bag item in a slot. A hand item in either hand, a two-handed one
## takes both (whatever was in them goes back in the bag), an accessory in
## the accessory slot. False if it can't go there.
func equip(item: String, slot: String) -> bool:
	if not bag.has(item):
		return false
	var it: Dictionary = Data.GEAR[item]
	if not fits(item, slot):
		return false
	bag.erase(item)
	match it.slot:
		"two":
			for s in ["left", "right"]:
				unequip(s)
			gear.right = item
		"hand", "weapon", "shield":
			if gear.right != "" and Data.GEAR[gear.right].slot == "two":
				unequip("right")
			unequip(slot)
			gear[slot] = item
		_:
			unequip("accessory")
			gear.accessory = item
	return true


## Whether an item goes in a slot: a weapon the right hand, a shield the
## left, an accessory its own; a hand item either hand.
func fits(item: String, slot: String) -> bool:
	match Data.GEAR[item].slot:
		"weapon":
			return slot == "right"
		"shield":
			return slot == "left"
		"accessory":
			return slot == "accessory"
		"two":
			return slot != "accessory"
	return slot != "accessory"


## Take what's in a slot back into the bag (a two-handed item, from either hand).
func unequip(slot: String) -> void:
	if slot == "left" and gear.right != "" and Data.GEAR[gear.right].slot == "two":
		slot = "right"
	if gear[slot] != "":
		bag.append(gear[slot])
		gear[slot] = ""


## A number rising off an enemy (its place) or your health (-1).
func _pop(at: int, text: String, col: Color) -> void:
	popups.append([at, text, col, 0.8])


func _process(delta: float) -> void:
	update_note -= delta
	if follow_screen and _upright_now() != L.upright:
		set_layout(_upright_now())
	for k in shake:
		shake[k] = maxf(0.0, shake[k] - delta)
	for e in enemies:
		if e != null:
			e.shake = maxf(0.0, e.shake - delta)
	if all_in_view:  # nothing to look up to: it's all on screen
		look = 0.0
		look_to = 0.0
	if not look_held:
		look = move_toward(look, look_to, delta * SWAP_SPEED)
	for a in anims:
		a[2] -= delta
	anims = anims.filter(func(a): return a[2] > 0.0)
	table.set_look(look)
	stage.update()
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

## Touches and clicks go to the HUD (it lives in its own small viewport).
func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch or e is InputEventScreenDrag or e is InputEventMouseButton:
		hud._input(e)


## Whether to lay the table out upright: the screen is taller than wide.
func _upright_now() -> bool:
	var s := DisplayServer.window_get_size()
	return s.y > s.x


func set_layout(upright: bool) -> void:
	L = Layout.get_layout(upright, all_in_view)
	get_tree().root.content_scale_size = L.size
	table.set_layout(L)
	hud_vp.size = L.size
	if not enemies.is_empty():
		stage.build()


## The ROTATION button: AUTO, PORTRAIT, LANDSCAPE in turn; kept for next time.
func next_rotation() -> void:
	rotation = ROTATIONS[(ROTATIONS.find(rotation) + 1) % ROTATIONS.size()]
	_apply_rotation()
	_save_settings()


## The SYMBOL DICE button: on or off (the next fight deals its dice and card).
func toggle_symbols() -> void:
	symbol_mode = not symbol_mode
	Rules.small = small_numbers or symbol_mode
	_save_settings()


## The SMALL NUMBERS button: on or off - your health and the enemies' (now)
## rescaled to match.
func toggle_small() -> void:
	var was_small := small_numbers
	small_numbers = not small_numbers
	Rules.small = small_numbers
	var f := Rules.SMALL_PLAYER_HP if small_numbers else 1.0 / Rules.SMALL_PLAYER_HP
	max_hp = maxi(1, roundi(max_hp * f))
	hp = clampi(roundi(hp * f), 1, max_hp)
	for e in enemies:
		if e != null:
			var g := Rules.SMALL_ENEMY_HP if not was_small else 1.0 / Rules.SMALL_ENEMY_HP
			e.max_hp = maxi(1, roundi(e.max_hp * g))
			e.hp = clampi(roundi(e.hp * g), 0 if e.hp <= 0 else 1, e.max_hp)
	_save_settings()


## The FIXED AMOUNTS button: on or off.
func toggle_fixed() -> void:
	fixed_amounts = not fixed_amounts
	Rules.fixed = fixed_amounts
	_save_settings()


## The AUTO CARD button: on or off.
func toggle_auto_card() -> void:
	auto_card = not auto_card
	_save_settings()


## The VIEW button: LOOK UP (tilt up to the enemies) or ALL IN VIEW.
func toggle_view() -> void:
	all_in_view = not all_in_view
	look = 0.0 if all_in_view else look
	look_to = look
	set_layout(L.upright)
	stage.update()  # the standing cards gone (or back) at once
	_save_settings()


func _save_settings() -> void:
	if DisplayServer.get_name() == "headless":  # the tests: leave the player's settings alone
		return
	var cf := ConfigFile.new()
	cf.set_value("screen", "rotation", rotation)
	cf.set_value("screen", "all_in_view", all_in_view)
	cf.set_value("screen", "auto_card", auto_card)
	cf.set_value("play", "fixed", fixed_amounts)
	cf.set_value("play", "small", small_numbers)
	cf.set_value("play", "symbols", symbol_mode)
	cf.set_value("play", "dice", dice_mode())
	cf.save(SETTINGS)


func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS) == OK:
		rotation = str(cf.get_value("screen", "rotation", "auto"))
		auto_card = bool(cf.get_value("screen", "auto_card", true))
		fixed_amounts = bool(cf.get_value("play", "fixed", true))  # (a new key: on for everyone to start)
		small_numbers = bool(cf.get_value("play", "small", true))
		var dm: String = str(cf.get_value("play", "dice", "marked"))  # (a new key: MARKED DICE for everyone to start)
		symbol_mode = dm == "symbols"
		marked_mode = dm == "marked"
	Rules.small = small_numbers or symbol_mode
	Rules.fixed = fixed_amounts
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
