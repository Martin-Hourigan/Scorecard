extends Control
## Everything on the table that isn't a die, drawn as pixel art at the
## screen's own pixels: your scorecard, the enemy's card and the token showing
## what it will do, your health, block and the dice cup - where the layout
## (sideways or upright) puts them.
## The menu, the finds after a fight and the end of a run are papers laid on
## the table. Taps (and mouse clicks, made into taps) go to the game.

const Pal = preload("res://scripts/pal.gd")
const Data = preload("res://scripts/data.gd")
const Rules = preload("res://scripts/rules.gd")

var game
var face_of := -1  # painting one enemy's card face (the card standing at the table's end), or -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


var _sheet_id := -1  # the touch on the scorecard sheet (upright)
var _sheet_from := Vector2.ZERO
var _sheet_start := 0.0
var _sheet_moved := false
var _look_id := -1  # a touch outside the tray: a drag looks up or down, a tap taps
var _look_from := Vector2.ZERO
var _look_start := 0.0
var _look_moved := false


## In a fight (and its finds, and its end) the screen is the stage above and
## the table below, slid down by how far you look up.
func _on_table_view() -> bool:
	return game.mode in ["fight", "reward", "over"] and not game.enemies.is_empty()


## How far down the screen a thing lying on the table at screen y (looking
## straight down) has gone, with the view tilted up.
func shift_at(y: float) -> float:
	if not _on_table_view():
		return 0.0
	var t = game.table
	return roundf(t.screen(t.world(Vector2(0, y))).y - y)


## ...for the tray (where taps on the table are worked out).
func shift() -> float:
	return shift_at(game.L.tray.get_center().y)


## What's drawn next rides on the table at screen y.
func _ride(y: float) -> void:
	draw_set_transform(Vector2(0, shift_at(y)))


## Where the strip of plates along the table's far edge is, on screen: above
## it, taps go to the enemies.
func stage_bottom() -> float:
	if game.L.get("flat", false):
		return float(game.L.stage_h)
	return float(game.L.strip) + shift_at(float(game.L.strip))


func _input(e: InputEvent) -> void:
	if face_of >= 0:
		return
	if e is InputEventScreenTouch and e.pressed and game.tip != "" and not game.options_open:
		game.tip = ""  # a tip shown: any tap clears it (and still does what it does)
	if game.pending_blow > 0 and game.mode == "fight" and e is InputEventScreenTouch:
		var at_enemy := enemy_at(e.position)
		if at_enemy in game.reachable_enemies():  # a blow waiting: it lands on the one tapped
			if e.pressed:
				game.land_blow(at_enemy)
			get_viewport().set_input_as_handled()
			return
	if _options_input(e):
		return
	if _map_input(e):
		return
	if e is InputEventScreenTouch:
		var local: Vector2 = e.position - Vector2(0, shift())
		if e.pressed:
			if game.expanded >= 0:  # an enemy's card open: any tap closes it
				game.expanded = -1
			elif _on_table_view() and game.L.swap.size.x > 0 and game.L.swap.grow(3).has_point(e.position):
				swap()
			elif _on_sheet(e.position):
				_sheet_id = e.index
				_sheet_from = e.position
				_sheet_start = game.sheet
				_sheet_moved = false
			elif _on_table_view() and not _in_play_area(e.position):
				_look_id = e.index
				_look_from = e.position
				_look_start = game.look
				_look_moved = false
			else:
				tap(local)
		elif e.index == _look_id:
			_look_id = -1
			game.look_held = false
			if _look_moved:  # let go of a drag: it settles up or down
				game.look_to = 1.0 if game.look > (0.3 if _look_start < 0.5 else 0.7) else 0.0
			else:
				_tap_outside(e.position)
		elif e.index == _sheet_id:
			_sheet_release(e.position)
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.pressed and _on_table_view() and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		game.look_to = 1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 0.0  # the mouse wheel swaps too
		get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag and e.index == _look_id:
		if _look_from.distance_to(e.position) > 4.0 and not game.all_in_view:
			_look_moved = true
			game.look_held = true
		if _look_moved:
			var travel: float = float(game.L.stage) - float(game.L.strip)
			game.look = clampf(_look_start + (e.position.y - _look_from.y) / travel, 0.0, 1.0)
		get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag and e.index == _sheet_id:
		if _sheet_from.distance_to(e.position) > 4.0:
			_sheet_moved = true
			game.sheet_held = true
		if _sheet_moved:
			game.sheet = clampf(_sheet_start + (_sheet_from.y - e.position.y) / maxf(1.0, _sheet_travel()), 0.0, 1.0)
		get_viewport().set_input_as_handled()


## The play area: the tray and the shelf (where you roll and keep dice),
## wherever the table has slid to. Touches there are always taps.
func _in_play_area(p: Vector2) -> bool:
	if p.y < stage_bottom() or game.look > 0.05:
		return false
	var local := p - Vector2(0, shift())
	return game.table.TRAY.has_point(local) or game.table.SHELF.has_point(local)


## The swap button: from the enemies to the table, or back.
func swap() -> void:
	game.look_to = 0.0 if game.look_to > 0.5 else 1.0


## A tap outside the tray and shelf: a box on the card, an enemy on the stage
## (on bare stage the view swaps), or the cup and so on.
func _tap_outside(p: Vector2) -> void:
	if game.mode == "reward":  # the finds lie over the stage
		tap(p - Vector2(0, shift()))
		return
	if game.mode == "fight" and not game.L.get("sheet", false) and card_rect().has_point(p):
		for r in rows():  # the card (sideways), where it is on screen
			if r[1].has_point(p):
				game.tap_box(r[0], true)
		return
	if p.y < stage_bottom():
		var hit := enemy_at(p)
		if hit >= 0 and game.strike(hit):  # an attack picked on the card: it hits the one tapped
			return
		if hit >= 0 and (hit == game.target or not hit in game.reachable_enemies()) and game.mode == "fight":
			game.expanded = hit  # picked already (or out of reach): open its card up big
		elif hit >= 0:
			game.pick_target(hit)
		elif game.mode == "fight" and not game.all_in_view:
			game.look_to = 0.0 if game.look_to > 0.5 else 1.0
		return
	if game.look > 0.05 and game.mode == "fight":  # looking up, the table tapped: look back down
		game.look_to = 0.0
		return
	tap(p - Vector2(0, shift()))


## Upright, in a fight: is this point on the scorecard sheet?
func _on_sheet(p: Vector2) -> bool:
	return game.mode == "fight" and game.L.get("sheet", false) and card_rect().has_point(p)


## Let go of the sheet: dragged, it settles open or tucked away; just
## tapped, a box is tapped - or, on its top edge, it opens or tucks away.
func _sheet_release(p: Vector2) -> void:
	_sheet_id = -1
	game.sheet_held = false
	if _sheet_moved:
		game.sheet_to = 1.0 if game.sheet > (0.3 if _sheet_start < 0.5 else 0.7) else 0.0
		return
	for r in rows():
		if r[1].has_point(p):
			game.tap_box(r[0], true)
			return
	game.sheet_to = 0.0 if game.sheet_to > 0.5 else 1.0


## How far the sheet slides between tucked away and all showing.
func _sheet_travel() -> float:
	return maxf(0.0, _card_height() - float(game.L.peek))


func _card_height() -> float:
	return 18.0 + _card_depth() * float(game.L.get("row_h", 17)) + 4.0


## How many rows deep the card is: its longer column, then the special rows
## along the bottom, two across.
func _card_depth() -> int:
	var n := {"left": 0, "right": 0, "bottom": 0}
	for e in shown_card():
		n[e.get("side", "left")] += 1
	return maxi(n.left, n.right) + ceili(n.bottom / 2.0)


## Where the scorecard is now: fixed sideways; upright, as far up as it's drawn.
func card_rect() -> Rect2:
	var card: Rect2 = game.L.card
	if not game.L.get("sheet", false):
		return card
	var h := _card_height()
	var up: float = 1.0 if game.mode in ["shop", "equip"] else game.sheet  # shown whole there
	var top: float = game.L.size.y - game.L.peek - _sheet_travel() * up
	return Rect2(card.position.x, top, card.size.x, h)


## The card's rows: [box id, rect], down one column or two.
## Two columns fill across, a row at a time, so the first row (your hands'
## boxes) is the one that shows with the sheet tucked away.
func rows() -> Array:
	var card := card_rect()
	var cols: int = game.L.card_cols
	var out := []
	var per := _card_depth()
	var h: float = game.L.get("row_h", minf(20.0, floorf((card.size.y - 18.0) / maxf(1.0, per))))
	if not game.L.get("sheet", false):  # fixed in place: rows no taller than fit
		h = minf(h, floorf((card.size.y - 20.0) / maxf(1.0, per)))
	var w := floorf((card.size.x - 6.0) / cols)
	var down := {"left": 0, "right": 0}
	var bottom := []
	for e in shown_card():
		if e.get("side", "left") == "bottom":
			bottom.append(e)
			continue
		var col := 0 if e.get("side", "left") == "left" else 1
		out.append([e.id, Rect2(card.position.x + 3 + col * w, card.position.y + 16 + down[e.side if e.has("side") else "left"] * h, w - 2, h)])
		down[e.side if e.has("side") else "left"] += 1
	var below: int = maxi(down.left, down.right)
	for k in bottom.size():  # the special rows: along the bottom, two across
		out.append([bottom[k].id, Rect2(card.position.x + 3 + (k % 2) * w, card.position.y + 16 + (below + k / 2) * h, w - 2, h)])
	return out


## The finds on offer: [find, rect], three slips across the tray.
func slips() -> Array:
	var area: Rect2 = game.L.get("reward_area", game.L.tray)
	var w := minf(60.0, floorf((area.size.x - 12.0) / 3.0))
	var out := []
	for i in game.finds.size():
		var r := Rect2(roundf(area.get_center().x + (i - 1) * (w + 4) - w * 0.5), area.position.y + 6, w, minf(110.0, area.size.y - 12))
		if game.finds[i] == game.reward_pick:
			r.position.y -= 3  # picked: lifted
		out.append([game.finds[i], r])
	return out


## The scorecard to show: with the find picked laid on it, or as it is.
func shown_card() -> Array:
	if not _previewing():
		return game.card
	_work_out_preview()
	return _pv_card


## The card as it is (to see what a pick changes): in a shop or the equip
## screen, from what you hold now.
func _base_card() -> Array:
	if not game.mode in ["shop", "equip"]:
		return game.card
	_work_out_preview()
	return _pv_base


var _pv_card: Array = []
var _pv_base: Array = []
var _pv_frame := -1
var _pv_find := "-"


func _work_out_preview() -> void:
	var frame := Engine.get_process_frames()
	var find := _trying()
	if _pv_frame != frame or _pv_find != find:  # worked out once a frame
		_pv_card = game.preview_card(find)
		_pv_base = game.preview_card("") if game.mode in ["shop", "equip"] else game.card
		_pv_frame = frame
		_pv_find = find


## What's being tried on the card: the find picked, the shop's thing picked,
## the bag item picked up ("" for nothing).
func _trying() -> String:
	match game.mode:
		"reward":
			return game.reward_pick
		"shop":
			if shop_pick >= 0 and shop_pick < game.shop.size() and not game.shop[shop_pick][2]:
				return game.shop[shop_pick][0]
		"equip":
			return game.picked
	return ""


func _previewing() -> bool:
	return (game.mode == "reward" and game.reward_pick != "") or game.mode in ["shop", "equip"]


func _shown_entry(id: String) -> Dictionary:
	for e in shown_card():
		if e.id == id:
			return e
	return {}


## Whether a row on the shown card differs from the card as it is (a find
## laid on it, to see what it changes).
func _changed_row(e: Dictionary) -> bool:
	if not _previewing() or _trying() == "":
		return false
	var was := {}
	for b in _base_card():
		if b.id == e.id:
			was = b
	return was.is_empty() or was.def != e.def or was.item != e.item or was.get("overlay", "") != e.get("overlay", "")


func _mid() -> Vector2:
	return Vector2(game.L.size) * 0.5


func menu_buttons() -> Dictionary:
	var m := _mid()
	return {
		"start": Rect2(m.x - 40, m.y + 4, 80, 18),
		"options": Rect2(m.x - 40, m.y + 28, 80, 14),
		"update": Rect2(m.x - 50, m.y + 50, 100, 14),
	}


func tap(p: Vector2) -> void:
	match game.mode:
		"menu":
			var mb := menu_buttons()
			if mb.start.has_point(p):
				game.new_run()
			elif mb.options.has_point(p):
				game.options_open = true
			elif mb.update.has_point(p):
				game.update_tap()
		"over":
			game.mode = "menu"
		"reward":
			for s in slips():
				if s[1].has_point(p):
					game.pick_find(s[0])
		"equip":
			_tap_equip(p)
		"map":
			_tap_map(p)
		"shop":
			_tap_shop(p)
		"rest":
			_tap_rest(p)
		"event":
			var er := event_rects()
			for k in er.choices.size():
				if er.choices[k].has_point(p):
					game.choose(k)
					return
		"fight":
			if game.L.end.grow(2).has_point(p):
				if game.can_refresh():
					game.refresh_card()
				else:
					game.end_turn()
				return
			if game.L.you.has_point(p):
				game.tip = "you"
				return
			var ch := charm_at(p)
			if ch != "":
				game.tip = "charm:" + ch
				return
			var d = game.table.die_at(p)
			if d != null and game.symbol_mode and game.selected != "" and game.pick_die(game.table.dice.find(d)):
				return  # symbol dice: a die tapped for the row picked
			if d != null:
				game.toggle_keep(d)
			elif game.L.cup.grow(4).has_point(p):
				game.cup()
			elif game.table.TRAY.has_point(p):
				game.roll()


# ── Drawing ────────────────────────────────────────────────────────────────────

func _paper(r: Rect2, tint := Pal.PAPER) -> void:
	draw_rect(Rect2(r.position + Vector2(2, 2), r.size), Pal.SHADOW)
	draw_rect(r, tint)
	draw_rect(r, tint.darkened(0.18), false, 1.0)


func _text(at: Vector2, s: String, col: Color, scale := 1) -> int:
	return Pal.text(self, at, s, col, scale)


func _text_right(right: Vector2, s: String, col: Color) -> void:
	Pal.text(self, right - Vector2(Pal.width(s) - 1, 0), s, col)


func _text_mid(mid_x: float, y: float, s: String, col: Color, scale := 1) -> void:
	Pal.text(self, Vector2(roundi(mid_x - (Pal.width(s, scale) - scale) * 0.5), y), s, col, scale)


func _draw() -> void:
	if face_of >= 0:
		_draw_face()
		return
	if game.mode == "menu":
		_draw_menu()
		if game.options_open:
			_draw_options()
		return
	if game.mode in ["map", "shop", "rest", "event"] or game.enemies.is_empty():
		if game.mode == "map":
			_draw_map()
		elif game.mode == "shop":
			_draw_shop()
			_draw_card()
		elif game.mode == "rest":
			_draw_rest()
		elif game.mode == "event":
			_draw_event()
		elif game.mode == "equip":
			_draw_equip()
			_draw_card()
		_draw_popups()
		if game.mode in ["shop", "rest", "event"]:
			_draw_map_button()
		if game.mode in ["shop", "rest", "event", "map", "equip"]:
			_draw_cog()
		if game.map_peek:
			_draw_map_peek()
		if game.options_open:
			_draw_options()
		return
	if game.mode == "equip":
		_draw_equip()
		_draw_card()
		_draw_popups()
		_draw_cog()
		if game.options_open:
			_draw_options()
		return
	_draw_big_numbers()  # on the dice, wherever the view has them
	_draw_you()  # each thing rides on the table where it lies
	if game.mode == "over":
		var c: Vector2 = game.L.tray.get_center()
		_ride(c.y)
		_paper(Rect2(c.x - 72, c.y - 30, 144, 60))
		_text_mid(c.x, c.y - 16, "THE RUN IS WON" if game.won else "YOU FELL", Pal.INK, 2)
		var floor_at: int = game.places[game.at].floor + 1 if game.at >= 0 else 0
		_text_mid(c.x, c.y + 8, "ACT %d  FLOOR %d" % [game.act + 1, floor_at], Pal.PENCIL)
		_text_mid(c.x, c.y + 18, "TAP", Pal.PENCIL)
	draw_set_transform(Vector2.ZERO)
	_draw_stage()
	if game.mode == "reward":  # the finds over the stage (the enemies are gone)
		_ride(game.L.get("reward_area", game.L.tray).get_center().y)
		_draw_finds()
		draw_set_transform(Vector2.ZERO)
	_draw_card()  # held where it is, whichever way you look
	_draw_anims()
	if game.pending_blow > 0 and game.mode == "fight":
		_draw_pending_blow()
	if game.mode == "fight":
		_draw_tip()
	if game.expanded >= 0 and game.alive(game.expanded):
		_draw_expanded(game.expanded)
	if game.mode == "fight" and not game.all_in_view:
		_draw_swap()
	_draw_popups()
	_draw_map_button()
	_draw_cog()
	if game.map_peek:
		_draw_map_peek()
	if game.options_open:
		_draw_options()


func _draw_popups() -> void:
	for p in game.popups:
		var a: float = clampf(p[3] / 0.3, 0.0, 1.0)
		var at: Vector2 = plate(p[0]).get_center() + Vector2(0, -4) if p[0] >= 0 else game.L.you.get_center() + Vector2(0, 16 + shift_at(game.L.you.get_center().y))
		_text_mid(at.x, at.y - (0.8 - p[3]) * 14.0, p[1], Color(p[2], a), 2)


func _draw_card() -> void:
	var card := card_rect()
	_paper(card)
	if game.L.get("sheet", false):  # a little tab to pull it up by
		draw_rect(Rect2(card.get_center().x - 10, card.position.y + 2, 20, 1), Pal.PAPER_DARK)
	_text_mid(card.get_center().x, card.position.y + 5, "SCORECARD", Pal.INK)
	draw_rect(Rect2(card.position.x + 3, card.position.y + 13, card.size.x - 6, 1), Pal.INK)
	var rolled: bool = game.rolled and game.table.state == "idle" and game.mode in ["fight", "reward"]
	_draw_laid_cards()
	for r in rows():
		var e: Dictionary = _shown_entry(r[0])
		var rc: Rect2 = r[1]
		var y := rc.position.y
		if e.used:  # crossed out: greyed over, out of play until the card is fresh
			draw_rect(rc.grow(-1), Color(Pal.PAPER_DARK, 0.75))
		var name_col := Pal.INK if not e.used else Pal.PENCIL
		if e.item != "" and not e.used:  # changed by something you hold: its colour
			name_col = _ink_of(e.item)
		_text(Vector2(rc.position.x + 2, y + 2), e.def.name, name_col)
		var use: Array = game.box_dice(e) if rolled and not game.symbol_mode else []  # (symbol dice: you tap them)
		if use.is_empty():
			_text(Vector2(rc.position.x + 2, y + 8), Data.need_text(e.def.need), Pal.PENCIL)
		else:  # the dice it would use, small; more than fit: "+n" for the rest
			var x := rc.position.x + 2
			var stop := rc.end.x - (20.0 if e.def.get("target", "one") != "one" else 13.0)  # clear of the icons
			for k in use.size():
				var i: int = use[k]
				var w := Pal.width(str(game._value(i))) + 3
				var left := use.size() - k - 1
				if x + w > stop - (Pal.width("+%d" % (left + 1)) + 1 if left > 0 else 0):
					_text(Vector2(x, y + 8), "+%d" % (use.size() - k), Pal.PENCIL)
					break
				x += _mini_die(Vector2(x, y + 8), game.table.dice[i], game._value(i)) + 1
		if e.item == "" and e.get("overlay", "") == "":  # the page's own rule (a card laid on it hides it)
			draw_rect(Rect2(rc.position.x, rc.end.y - 1, rc.size.x, 1), Pal.RULE)
		elif e.item != "" and e.get("overlay", "") == "":  # one row to the next on an item's card: a faint fold
			for x in range(int(rc.position.x) + 3, int(rc.end.x) - 3, 2):
				draw_rect(Rect2(x, rc.end.y - 1, 1, 1), Data.GEAR[e.item].color.lerp(Pal.PAPER, 0.4))
		if e.def.get("always", false) and not game.symbol_mode:  # a ring by the name: always there (symbol dice: they all are)
			draw_arc(Vector2(rc.position.x + Pal.width(e.def.name) + 5, y + 4), 2.0, 0.0, TAU, 8, Pal.PENCIL, 1.0)
		var right := Vector2(rc.end.x - 3, y + 2)
		if e.used:  # crossed out, what it did written in
			draw_rect(Rect2(rc.position.x + 1, y + 4, Pal.width(e.def.name) + 2, 1), Pal.INK)
			_text_right(right, _amount_text(e.def, e.wrote) if e.wrote > 0 else "X", Pal.PENCIL)
		elif rolled and e.id != "one":  # (BASIC: a die is tapped; no number)
			var n: int = game.preview(e)
			var mo: Dictionary = game.marked_outcome(e) if game.marked_mode and not e.def.get("empty", false) else {}
			if not mo.is_empty() and mo.damage > 0 and mo.block > 0:  # (marked dice: a hit and a block both)
				var both := "%d+%d" % [mo.damage, mo.block]
				_text_right(right, both, Pal.RED)
			else:
				_text_right(right, _amount_text(e.def, n) if n >= 0 else "-", Pal.RED if n >= 0 else Pal.PENCIL)
			if not mo.is_empty() and not mo.stars.is_empty():  # a star in it: a small gold one by the number
				draw_rect(Rect2(right.x - Pal.width(str(n)) - 6, y + 3, 3, 3), Pal.GOLD)
		_effect_icon(Vector2(rc.end.x - 10, y + 8), game.box_effect(e) if not e.def.get("empty", false) else "")
		var also_x := rc.end.x - 17 - (7 if e.def.get("target", "one") != "one" else 0)
		for k in e.def.get("also", {}):  # and what else it does, smaller sign beside
			_effect_icon(Vector2(also_x, y + 8), k)
			also_x -= 7
		match e.def.get("target", "one"):  # hits a row: three dots; goes through: an arrow
			"front":
				for k in 3:
					draw_rect(Rect2(Vector2(rc.end.x - 18 + k * 2, y + 10), Vector2(1, 1)), Pal.PENCIL)
			"pierce":
				draw_rect(Rect2(Vector2(rc.end.x - 18, y + 10), Vector2(4, 1)), Pal.PENCIL)
				draw_rect(Rect2(Vector2(rc.end.x - 15, y + 9), Vector2(1, 3)), Pal.PENCIL)
		if game.selected == r[0]:  # ringed in pencil
			draw_rect(rc.grow(-1), Pal.RED, false, 1.0)
		if _changed_row(e):  # what the find picked would change: pulsing red
			var a := 0.45 + 0.45 * sin(Time.get_ticks_msec() / 130.0)
			draw_rect(rc.grow(1), Color(Pal.RED, a), false, 1.0)
		if e.get("sealed", false):  # sealed for the turn: hatched over in red
			draw_rect(rc.grow(-1), Color(HUD_SEAL, 0.12))
			var x0 := int(rc.position.x) + 1
			while x0 < rc.end.x - 1:
				for k in int(rc.size.y) - 3:
					var px := x0 + k
					if px < rc.end.x - 1:
						draw_rect(Rect2(px, rc.position.y + 1 + k, 1, 1), Color(HUD_SEAL, 0.55))
				x0 += 6
			draw_rect(rc.grow(-1), HUD_SEAL, false, 1.0)


const HUD_SEAL := Color(0.6, 0.22, 0.15)


## A row's number as written on the card: two blows as each blow X2 (10X2).
func _amount_text(d: Dictionary, n: int) -> String:
	if d.get("split", false):
		return "%dX2" % (n / 2)
	return str(n)


## The cards laid on the scorecard, like real cards on the page: one for
## each thing you hold, reaching from the first row it changes to the last
## (a window cut in it over any row between that it leaves alone), and each
## overlay card over its own row, on top. A card sticks out past its rows,
## most on its outer side, where its name runs - up on the left, down on the
## right.
func _draw_laid_cards() -> void:
	var by_item := {}
	var all_rows := []
	for r in rows():
		all_rows.append(r[1])
		var e: Dictionary = _shown_entry(r[0])
		if e.item != "":  # an item's rows in the columns one card, its rows along the bottom another
			var key: String = e.item + ("|bottom" if e.get("side", "") == "bottom" else "")
			if not by_item.has(key):
				by_item[key] = []
			by_item[key].append(r[1])
	for key in by_item:
		var item: String = key.split("|")[0]
		_laid_card(by_item[key], Data.GEAR[item].color, Data.GEAR[item].name + "+".repeat(Rules.level(item, game.upgraded)), false, all_rows)
	for r in rows():
		var e: Dictionary = _shown_entry(r[0])
		if e.get("overlay", "") != "":
			_laid_card([r[1]], Data.OVERLAYS[e.overlay].color, Data.OVERLAYS[e.overlay].name, true, all_rows)


## One card on the page over the rows `mine`: a shadow, a dark edge, a
## tinted face, a lit top edge, rounded corners; windows over the rows it
## spans but doesn't change; its name sideways in its outer margin; an
## overlay card also has a folded corner.
func _laid_card(mine: Array, col: Color, title: String, overlay: bool, all_rows: Array) -> void:
	var span: Rect2 = mine[0]
	for rc in mine:
		span = span.merge(rc)
	var left_side: bool = span.get_center().x < card_rect().get_center().x
	var out := 7.0  # the margin its name runs in
	var c := Rect2(span.position.x - (out if left_side else 2.0), span.position.y - 1, span.size.x + out + 2.0, span.size.y + 1)
	draw_rect(Rect2(c.position + Vector2(2, 2), c.size), Color(Pal.SHADOW, 0.6))
	draw_rect(c, col.darkened(0.45))
	var face := col.lerp(Pal.PAPER, 0.8 if not overlay else 0.7)
	draw_rect(c.grow(-1), face)
	draw_rect(Rect2(c.position + Vector2(1, 1), Vector2(c.size.x - 2, 1)), col.lerp(Pal.PAPER, 0.92))
	for corner in [c.position, Vector2(c.end.x - 1, c.position.y), Vector2(c.position.x, c.end.y - 1), c.end - Vector2.ONE]:
		draw_rect(Rect2(corner, Vector2.ONE), Pal.PAPER)  # its corners rounded off
	for rc in all_rows:  # windows cut in it: the page shows through
		if span.encloses(rc) and not rc in mine:
			var hole := Rect2(rc.position + Vector2(0, 1), rc.size - Vector2(0, 2))
			draw_rect(hole, Pal.PAPER)
			draw_rect(hole, col.darkened(0.45), false, 1.0)
			draw_rect(Rect2(hole.position + Vector2(1, 1), Vector2(hole.size.x - 2, 1)), Color(Pal.SHADOW, 0.3))  # the card's thickness
	if overlay:  # the top-right corner folded down
		for k in 4:
			draw_rect(Rect2(c.end.x - 5 + k, c.position.y + 1, 4 - k, 1), col.darkened(0.25))
			draw_rect(Rect2(c.end.x - 1, c.position.y + k, 1, 1), Pal.PAPER)
	var name := fit_name(title, c.size.y - 4.0)
	var ink := col.darkened(0.5)
	if left_side:  # up the left
		draw_set_transform(Vector2(c.position.x + 1, c.end.y - 2), -PI / 2.0)
	else:  # down the right
		draw_set_transform(Vector2(c.end.x - 1, c.position.y + 2), PI / 2.0)
	_text(Vector2.ZERO, name, ink)
	draw_set_transform(Vector2.ZERO)


## A die drawn small on the card: its colour, its number. Returns its width.
func _mini_die(at: Vector2, d, n: int) -> int:
	var body := _die_colour(d)
	var txt := str(n)
	var w := Pal.width(txt) + 1
	draw_rect(Rect2(at, Vector2(w + 1, 7)), body.darkened(0.35))
	draw_rect(Rect2(at + Vector2(0, 0), Vector2(w, 6)), body)
	_text(at + Vector2(1, 0), txt, Pal.INK if body.get_luminance() > 0.55 else Pal.PAPER)
	return w + 1


func _die_colour(d) -> Color:
	return d.get_meta("body", Color(0.95, 0.91, 0.82))


## A tiny sign of what a box does: a blade, a shield, a cross.
func _effect_icon(at: Vector2, effect: String, col := Color(0, 0, 0, 0)) -> void:
	if col.a == 0.0:  # its own colour: orange sword, blue shield, red heart
		col = EFFECT_COLOR.get(effect, Pal.PENCIL)
	match effect:
		"damage":  # a sword: a broad blade up to the right, a crossguard, the grip
			var rows := ["....##", "...###", "#.###.", ".###..", ".##...", "#..#.."]
			for y in rows.size():
				for x in rows[y].length():
					if rows[y][x] == "#":
						draw_rect(Rect2(at + Vector2(x, y - 1), Vector2.ONE), col)
		"block":
			draw_rect(Rect2(at + Vector2(0, 0), Vector2(5, 3)), col)
			draw_rect(Rect2(at + Vector2(1, 3), Vector2(3, 1)), col)
			draw_rect(Rect2(at + Vector2(2, 4), Vector2(1, 1)), col)
		"heal":  # a heart
			draw_rect(Rect2(at + Vector2(0, 0), Vector2(2, 1)), col)
			draw_rect(Rect2(at + Vector2(3, 0), Vector2(2, 1)), col)
			draw_rect(Rect2(at + Vector2(0, 1), Vector2(5, 2)), col)
			draw_rect(Rect2(at + Vector2(1, 3), Vector2(3, 1)), col)
			draw_rect(Rect2(at + Vector2(2, 4), Vector2(1, 1)), col)
		"buff":
			draw_rect(Rect2(at + Vector2(2, 0), Vector2(1, 5)), col)
			draw_rect(Rect2(at + Vector2(0, 2), Vector2(5, 1)), col)
		"debuff":
			draw_rect(Rect2(at + Vector2(0, 2), Vector2(5, 1)), col)


## A small picture of each enemy, made of shapes.
func _portrait(pic: Rect2, kind: String) -> void:
	var c := pic.get_center()
	match kind:
		"rat":
			draw_circle(c + Vector2(2, 6), 13.0, Color(0.45, 0.42, 0.42))
			draw_circle(c + Vector2(-12, 0), 7.0, Color(0.5, 0.47, 0.47))
			draw_circle(c + Vector2(-10, -7), 3.0, Color(0.75, 0.55, 0.55))
			draw_rect(Rect2(c + Vector2(-16, -1), Vector2(2, 2)), Color(0.1, 0.05, 0.05))
			for k in 14:
				draw_rect(Rect2(c + Vector2(14 + k, 12 - k / 3), Vector2(1, 1)), Color(0.75, 0.55, 0.55))
		"bandit":
			draw_circle(c + Vector2(0, 14), 16.0, Color(0.35, 0.25, 0.17))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-12, 4), c + Vector2(0, -20), c + Vector2(12, 4)]), Color(0.42, 0.3, 0.2))
			draw_circle(c + Vector2(0, -2), 6.0, Color(0.12, 0.09, 0.08))
			draw_rect(Rect2(c + Vector2(-3, -3), Vector2(2, 1)), Pal.BONE)
			draw_rect(Rect2(c + Vector2(2, -3), Vector2(2, 1)), Pal.BONE)
			draw_line(c + Vector2(14, 0), c + Vector2(22, -10), Color(0.8, 0.8, 0.85))
		"wolf":
			draw_circle(c + Vector2(0, 4), 12.0, Color(0.5, 0.5, 0.55))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-11, -2), c + Vector2(-8, -18), c + Vector2(-2, -6)]), Color(0.5, 0.5, 0.55))
			draw_colored_polygon(PackedVector2Array([c + Vector2(11, -2), c + Vector2(8, -18), c + Vector2(2, -6)]), Color(0.5, 0.5, 0.55))
			draw_circle(c + Vector2(0, 12), 6.0, Color(0.62, 0.62, 0.66))
			draw_rect(Rect2(c + Vector2(-1, 9), Vector2(3, 2)), Color(0.1, 0.1, 0.1))
			draw_rect(Rect2(c + Vector2(-6, 0), Vector2(2, 2)), Pal.GOLD)
			draw_rect(Rect2(c + Vector2(5, 0), Vector2(2, 2)), Pal.GOLD)
		"knight":
			_helmed(c, Color(0.6, 0.62, 0.68), Pal.RED)
		"drummer":
			_hooded(c, Color(0.6, 0.25, 0.2))
			draw_rect(Rect2(c + Vector2(-9, 7), Vector2(18, 10)), Color(0.78, 0.62, 0.36))
			draw_rect(Rect2(c + Vector2(-9, 7), Vector2(18, 2)), Pal.BONE)
			for k in 4:
				draw_rect(Rect2(c + Vector2(-8 + k * 5, 10), Vector2(1, 6)), Pal.RED.darkened(0.3))
			draw_line(c + Vector2(-14, -6), c + Vector2(-4, 6), Color(0.85, 0.8, 0.7))
			draw_line(c + Vector2(14, -6), c + Vector2(4, 6), Color(0.85, 0.8, 0.7))
		"thief":
			_hooded(c, Color(0.28, 0.28, 0.3), Pal.GOLD)
			draw_line(c + Vector2(10, 12), c + Vector2(18, 2), Color(0.85, 0.85, 0.9))
			draw_rect(Rect2(c + Vector2(8, 12), Vector2(4, 2)), Color(0.45, 0.3, 0.2))
		"spider":
			for s in [-1, 1]:
				for k in 4:
					var a := c + Vector2(s * 6, 2 + k * 3)
					draw_line(a, a + Vector2(s * 12, -8 + k * 5), Color(0.2, 0.15, 0.2))
					draw_line(a + Vector2(s * 12, -8 + k * 5), a + Vector2(s * 16, 4 + k * 4), Color(0.2, 0.15, 0.2))
			draw_circle(c + Vector2(0, 10), 10.0, Color(0.25, 0.18, 0.25))
			draw_circle(c + Vector2(0, -2), 6.0, Color(0.3, 0.22, 0.3))
			for k in 2:
				draw_rect(Rect2(c + Vector2(-3 + k * 4, -4), Vector2(2, 2)), Pal.RED)
			draw_rect(Rect2(c + Vector2(-2, 8), Vector2(4, 4)), Pal.RED.darkened(0.2))
		"chief":
			_portrait(pic, "bandit")
			_crown(c + Vector2(0, -21))
		"alpha":
			draw_circle(c + Vector2(0, 8), 17.0, Color(0.28, 0.26, 0.3))
			_portrait(pic, "wolf")
			draw_rect(Rect2(c + Vector2(-6, 0), Vector2(2, 2)), Pal.RED)
			draw_rect(Rect2(c + Vector2(5, 0), Vector2(2, 2)), Pal.RED)
			draw_rect(Rect2(c + Vector2(4, -5), Vector2(1, 8)), Pal.BONE)
		"ghoul":
			draw_circle(c + Vector2(0, 14), 15.0, Color(0.45, 0.52, 0.42))
			draw_circle(c + Vector2(-2, -2), 11.0, Color(0.6, 0.66, 0.55))
			draw_rect(Rect2(c + Vector2(-8, -5), Vector2(4, 4)), Color(0.12, 0.1, 0.1))
			draw_rect(Rect2(c + Vector2(2, -5), Vector2(4, 4)), Color(0.12, 0.1, 0.1))
			draw_rect(Rect2(c + Vector2(-6, 3), Vector2(10, 4)), Color(0.25, 0.08, 0.08))
			for k in 3:
				draw_rect(Rect2(c + Vector2(-5 + k * 3, 3), Vector2(1, 2)), Pal.BONE)
		"priest":
			_hooded(c, Color(0.85, 0.82, 0.74), Pal.INK)
			draw_rect(Rect2(c + Vector2(-1, 6), Vector2(3, 11)), Pal.GOLD)
			draw_rect(Rect2(c + Vector2(-4, 9), Vector2(9, 3)), Pal.GOLD)
		"witch":
			_hooded(c, Color(0.4, 0.25, 0.5), Color(0.5, 0.9, 0.4), true)
			draw_rect(Rect2(c + Vector2(-15, 4), Vector2(30, 2)), Color(0.3, 0.18, 0.38))
		"bat":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-4, 0), c + Vector2(-26, -12), c + Vector2(-20, 4), c + Vector2(-12, 2), c + Vector2(-6, 8)]), Color(0.25, 0.2, 0.25))
			draw_colored_polygon(PackedVector2Array([c + Vector2(4, 0), c + Vector2(26, -12), c + Vector2(20, 4), c + Vector2(12, 2), c + Vector2(6, 8)]), Color(0.25, 0.2, 0.25))
			draw_circle(c + Vector2(0, 2), 7.0, Color(0.3, 0.24, 0.3))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -3), c + Vector2(-4, -10), c + Vector2(-2, -4)]), Color(0.3, 0.24, 0.3))
			draw_colored_polygon(PackedVector2Array([c + Vector2(6, -3), c + Vector2(4, -10), c + Vector2(2, -4)]), Color(0.3, 0.24, 0.3))
			draw_rect(Rect2(c + Vector2(-3, 0), Vector2(2, 2)), Pal.RED)
			draw_rect(Rect2(c + Vector2(2, 0), Vector2(2, 2)), Pal.RED)
		"grave_knight":
			_helmed(c, Color(0.38, 0.45, 0.4), Color(0.3, 0.5, 0.3))
			for k in 4:
				draw_rect(Rect2(c + Vector2(-10 + k * 6, -18 + (k % 2) * 3), Vector2(3, 2)), Color(0.3, 0.5, 0.25))
		"necromancer":
			_hooded(c, Color(0.15, 0.13, 0.18), Color(0.5, 0.9, 0.4))
			draw_line(c + Vector2(-16, -14), c + Vector2(-16, 22), Color(0.5, 0.4, 0.3))
			draw_circle(c + Vector2(-16, -16), 4.0, Pal.BONE)
			draw_rect(Rect2(c + Vector2(-18, -17), Vector2(1, 1)), Pal.INK)
			draw_rect(Rect2(c + Vector2(-15, -17), Vector2(1, 1)), Pal.INK)
		"bone_king":
			_portrait(pic, "skeleton")
			_crown(c + Vector2(0, -18))
		"crossbow":
			_helmed(c, Color(0.55, 0.57, 0.6), Color(0.3, 0.45, 0.65))
			draw_rect(Rect2(c + Vector2(-18, 14), Vector2(36, 2)), Color(0.5, 0.35, 0.2))
			draw_rect(Rect2(c + Vector2(-1, 10), Vector2(2, 10)), Color(0.4, 0.28, 0.16))
		"mage":
			_hooded(c, Color(0.25, 0.35, 0.65), Color(0.6, 0.85, 1.0), true)
			draw_rect(Rect2(c + Vector2(13, -8), Vector2(3, 3)), Color(0.6, 0.85, 1.0))
			draw_rect(Rect2(c + Vector2(12, -2), Vector2(1, 1)), Color(0.6, 0.85, 1.0))
			draw_rect(Rect2(c + Vector2(17, -12), Vector2(1, 1)), Color(0.6, 0.85, 1.0))
		"shieldbearer":
			_helmed(c, Color(0.58, 0.6, 0.66), Pal.GOLD)
			draw_rect(Rect2(c + Vector2(-14, 2), Vector2(16, 20)), Color(0.55, 0.38, 0.22))
			draw_rect(Rect2(c + Vector2(-14, 2), Vector2(16, 20)), Color(0.75, 0.75, 0.78), false, 1.0)
			draw_rect(Rect2(c + Vector2(-7, 8), Vector2(2, 8)), Pal.GOLD)
		"chaplain":
			_hooded(c, Color(0.8, 0.74, 0.6), Pal.INK)
			draw_rect(Rect2(c + Vector2(-1, 6), Vector2(3, 11)), Pal.RED)
			draw_rect(Rect2(c + Vector2(-4, 9), Vector2(9, 3)), Pal.RED)
		"champion":
			_helmed(c, Color(0.78, 0.66, 0.34), Pal.BONE)
			draw_rect(Rect2(c + Vector2(-4, -27), Vector2(8, 5)), Pal.BONE)
		"warlord":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-11, -14), c + Vector2(-22, -26), c + Vector2(-14, -10)]), Pal.BONE)
			draw_colored_polygon(PackedVector2Array([c + Vector2(11, -14), c + Vector2(22, -26), c + Vector2(14, -10)]), Pal.BONE)
			_helmed(c, Color(0.32, 0.31, 0.33), Pal.RED)
		"drake":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-10, -12), c + Vector2(-16, -26), c + Vector2(-4, -14)]), Color(0.85, 0.8, 0.65))
			draw_colored_polygon(PackedVector2Array([c + Vector2(10, -12), c + Vector2(16, -26), c + Vector2(4, -14)]), Color(0.85, 0.8, 0.65))
			draw_circle(c + Vector2(0, -4), 12.0, Color(0.68, 0.2, 0.15))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-9, 0), c + Vector2(9, 0), c + Vector2(5, 20), c + Vector2(-5, 20)]), Color(0.72, 0.24, 0.16))
			draw_rect(Rect2(c + Vector2(-8, -7), Vector2(4, 2)), Pal.GOLD)
			draw_rect(Rect2(c + Vector2(5, -7), Vector2(4, 2)), Pal.GOLD)
			draw_rect(Rect2(c + Vector2(-4, 17), Vector2(2, 2)), Color(0.2, 0.05, 0.05))
			draw_rect(Rect2(c + Vector2(3, 17), Vector2(2, 2)), Color(0.2, 0.05, 0.05))
			for k in 3:
				draw_rect(Rect2(c + Vector2(-4 + k * 3, 12), Vector2(1, 3)), Pal.BONE)
		"archer":  # a green hood, a bow across
			draw_circle(c + Vector2(0, 16), 14.0, Color(0.3, 0.42, 0.25))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-11, 6), c + Vector2(0, -18), c + Vector2(11, 6)]), Color(0.36, 0.5, 0.3))
			draw_circle(c + Vector2(0, -1), 5.0, Color(0.1, 0.09, 0.08))
			draw_rect(Rect2(c + Vector2(-3, -2), Vector2(2, 1)), Pal.BONE)
			draw_rect(Rect2(c + Vector2(2, -2), Vector2(2, 1)), Pal.BONE)
			draw_arc(c + Vector2(-16, 2), 14.0, -1.1, 1.1, 10, Color(0.55, 0.38, 0.2), 2.0)
			draw_line(c + Vector2(-9, -10), c + Vector2(-9, 14), Color(0.85, 0.82, 0.75))
		"skeleton":
			draw_circle(c + Vector2(0, -4), 13.0, Color(0.85, 0.83, 0.76))
			draw_rect(Rect2(c + Vector2(-6, 8), Vector2(12, 7)), Color(0.85, 0.83, 0.76))
			draw_circle(c + Vector2(-5, -5), 3.0, Color(0.1, 0.08, 0.08))
			draw_circle(c + Vector2(5, -5), 3.0, Color(0.1, 0.08, 0.08))
			draw_rect(Rect2(c + Vector2(-1, 1), Vector2(2, 3)), Color(0.1, 0.08, 0.08))
			for k in 4:
				draw_rect(Rect2(c + Vector2(-5 + k * 3, 10), Vector2(1, 4)), Color(0.3, 0.28, 0.25))
		"ogre":
			draw_circle(c + Vector2(0, 6), 20.0, Color(0.42, 0.52, 0.3))
			draw_rect(Rect2(c + Vector2(-9, -2), Vector2(4, 3)), Color(0.9, 0.8, 0.3))
			draw_rect(Rect2(c + Vector2(5, -2), Vector2(4, 3)), Color(0.9, 0.8, 0.3))
			draw_rect(Rect2(c + Vector2(-8, 12), Vector2(16, 3)), Color(0.18, 0.12, 0.1))
			draw_rect(Rect2(c + Vector2(-8, 8), Vector2(2, 4)), Pal.BONE)
			draw_rect(Rect2(c + Vector2(6, 8), Vector2(2, 4)), Pal.BONE)


## A hooded figure: robe, hood (pointed: a hat), a shadowed face, two eyes.
func _hooded(c: Vector2, cloak: Color, eyes := Pal.BONE, pointed := false) -> void:
	draw_circle(c + Vector2(0, 16), 14.0, cloak.darkened(0.15))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-11, 6), c + Vector2(0, -27 if pointed else -18), c + Vector2(11, 6)]), cloak)
	draw_circle(c + Vector2(0, -1), 5.0, Color(0.1, 0.09, 0.08))
	draw_rect(Rect2(c + Vector2(-3, -2), Vector2(2, 1)), eyes)
	draw_rect(Rect2(c + Vector2(2, -2), Vector2(2, 1)), eyes)


## A helmeted figure: shoulders, a great helm with a slit, a crest on top.
func _helmed(c: Vector2, metal: Color, crest: Color) -> void:
	draw_circle(c + Vector2(0, 16), 11.0, metal.darkened(0.3))
	draw_rect(Rect2(c + Vector2(-11, -18), Vector2(22, 26)), metal)
	draw_rect(Rect2(c + Vector2(-9, -6), Vector2(18, 2)), Color(0.08, 0.08, 0.1))
	draw_rect(Rect2(c + Vector2(-1, -18), Vector2(2, 26)), metal.darkened(0.2))
	draw_rect(Rect2(c + Vector2(-2, -22), Vector2(4, 4)), crest)


func _crown(at: Vector2) -> void:
	draw_rect(Rect2(at + Vector2(-7, 2), Vector2(15, 3)), Pal.GOLD)
	for k in 3:
		draw_rect(Rect2(at + Vector2(-7 + k * 6, -1), Vector2(3, 3)), Pal.GOLD)
	draw_rect(Rect2(at + Vector2(-1, 3), Vector2(2, 1)), Pal.RED)


func _shield(at: Vector2, n: int) -> void:
	draw_rect(Rect2(at, Vector2(9, 7)), Color(0.45, 0.55, 0.65))
	draw_rect(Rect2(at + Vector2(2, 7), Vector2(5, 2)), Color(0.45, 0.55, 0.65))
	_text(at + Vector2(12, 2), str(n), Pal.INK)


func _draw_you() -> void:
	var off := Vector2(roundf(sin(game.shake.you * 60.0) * 2.0), 0) if game.shake.you > 0.0 else Vector2.ZERO
	var r := Rect2(game.L.you.position + off, game.L.you.size)
	var cup: Rect2 = game.L.cup
	_ride(r.get_center().y)
	_paper(r)
	# a heart and your health
	var h := r.position + Vector2(5, 7)
	for v in [Vector2(0, 1), Vector2(1, 0), Vector2(2, 1), Vector2(3, 0), Vector2(4, 1)]:
		draw_rect(Rect2(h + v, Vector2(1, 1)), Pal.RED)
	draw_rect(Rect2(h + Vector2(0, 1), Vector2(5, 2)), Pal.RED)
	draw_rect(Rect2(h + Vector2(1, 3), Vector2(3, 1)), Pal.RED)
	draw_rect(Rect2(h + Vector2(2, 4), Vector2(1, 1)), Pal.RED)
	_text(r.position + Vector2(13, 8), "%d/%d" % [game.hp, game.max_hp], Pal.INK)
	_coin(r.position + Vector2(r.size.x - 22, 14), game.gold)
	if game.block > 0:
		_shield(r.position + Vector2(48, 6), game.block)
	if game.poison > 0:  # poisoned: a green drop and how much, just under
		var chip := Rect2(r.position.x, r.end.y + 1, 24, 9)
		_paper(chip, Color(0.82, 0.88, 0.7))
		_move_icon(chip.position + Vector2(4, 5), "poison", VENOM)
		_text(chip.position + Vector2(9, 2), str(game.poison), VENOM.darkened(0.3))
	_ride(game.L.charms.y)
	_draw_charms()
	# END TURN: a paper button by the cup, inked in when you can
	var er: Rect2 = game.L.end
	_ride(er.get_center().y)
	var can_end: bool = game.can_end_turn()
	var refresh: bool = game.can_refresh()  # before you roll, boxes crossed out: spend the turn on the card
	_paper(er, Pal.PAPER if can_end or refresh else Pal.PAPER_DARK)
	if can_end and game.acted:
		draw_rect(er.grow(1), Pal.RED, false, 1.0)
	if refresh:
		_text_mid(er.get_center().x, er.position.y + er.size.y * 0.5 - 2, "REFRESH", Pal.INK)
	elif er.size.x >= 50:
		_text_mid(er.get_center().x, er.position.y + er.size.y * 0.5 - 2, "END TURN", Pal.INK if can_end else Pal.PENCIL)
	else:
		_text_mid(er.get_center().x, er.position.y + 4, "END", Pal.INK if can_end else Pal.PENCIL)
		_text_mid(er.get_center().x, er.position.y + 12, "TURN", Pal.INK if can_end else Pal.PENCIL)
	# the cup, with a notch for each roll left
	_ride(cup.get_center().y)
	var can: bool = game.can_roll()
	var leather := Color(0.36, 0.22, 0.14) if can else Color(0.24, 0.16, 0.11)
	draw_rect(Rect2(cup.position + Vector2(3, 4), cup.size - Vector2(4, 2)), Pal.SHADOW)
	draw_colored_polygon(PackedVector2Array([cup.position + Vector2(4, 0), cup.position + Vector2(cup.size.x - 4, 0),
		cup.end - Vector2(0, 0), Vector2(cup.position.x, cup.end.y)]), leather)
	draw_rect(Rect2(cup.position + Vector2(4, 0), Vector2(cup.size.x - 8, 3)), leather.darkened(0.4))
	for band in [8, cup.size.y - 9]:
		for x in range(int(cup.position.x + 3), int(cup.end.x - 3), 3):
			draw_rect(Rect2(Vector2(x, cup.position.y + band), Vector2(2, 1)), Color(0.86, 0.7, 0.42))
	var rolls: int = game.roll_count()
	for i in rolls:
		var lit: bool = i < game.rolls_left
		draw_circle(Vector2(cup.get_center().x + (i - (rolls - 1) * 0.5) * 9.0, cup.get_center().y + 2), 3.0,
			Pal.BONE if lit else leather.darkened(0.3))


## An item's colour, dark enough to write with on paper.
func _ink_of(item: String) -> Color:
	return Data.GEAR[item].color.darkened(0.45)


## What an item does, as lines: [text, colour]. short: for a narrow slip.
func item_lines(item: String, plus := false) -> Array:
	if Data.OVERLAYS.has(item):
		return overlay_lines(item)
	if Data.CHARMS.has(item):
		var lines := [["CHARM", Pal.PENCIL]]
		for l in Data.CHARMS[item].lines:
			lines.append([numbers(l), Data.CHARMS[item].color.darkened(0.45)])
		return lines
	var up: Array = game.upgraded + ([item] if plus else [])
	var it: Dictionary = Rules.item(item, up)
	var out := []
	out.append([{"hand": "ONE HAND", "two": "TWO HANDS", "accessory": "ACCESSORY", "weapon": "WEAPON", "shield": "SHIELD", "dice": "DICE"}[it.slot], Pal.PENCIL])
	for need in it.get("rows", {}):
		var r: Dictionary = Data.STANDARD[need].duplicate()
		out.append([Data.need_text(need), Pal.PENCIL])
		if it.rows[need].has("enhance"):  # makes the fighter's row stronger
			var en: Dictionary = it.rows[need].enhance
			var more := ("+%d" % en.add) if en.has("add") else ("+X%s" % en.mult)
			out.append(["  " + r.name.to_upper() + " " + more, _ink_of(item)])
		else:  # changes it to something else
			r.merge(it.rows[need], true)
			out.append(["  " + r.name.to_upper(), _ink_of(item)])
			out.append(["  " + _how_much(r) + _keyword_of(r), _ink_of(item), false, r.effect])
			for k in r.get("also", {}):
				out.append(["  +%d" % Rules.sc(int(r.also[k])), _ink_of(item), false, k])
	if it.has("dice"):
		out.append(["A D%d IS A D%d" % it.dice, _ink_of(item)])
	if it.has("add_die"):
		out.append(["+ A D%d" % it.add_die, _ink_of(item)])
	for id in it.get("adds", []):
		out.append([Data.need_text(it.get("adds_plus", {}).get(id, {}).get("need", Data.EXTRA[id].need)), Pal.PENCIL])
		out.append(["  + " + Data.EXTRA[id].name.to_upper(), _ink_of(item)])
	if it.has("rolls"):
		out.append(["+%d ROLL" % it.rolls, _ink_of(item)])
	for l in it.get("lines", []):
		out.append([numbers(l), _ink_of(item)])
	return out


## An upgrade, line by line: what stays, as it is; what changes, as it is
## now (in pencil, struck through) and then what it becomes (marked >).
func upgrade_lines(item: String) -> Array:
	var now := item_lines(item)
	var then := item_lines(item, true)
	var out := []
	for k in maxi(now.size(), then.size()):
		var was: String = now[k][0] if k < now.size() else ""
		if k < then.size() and was == then[k][0]:
			out.append(then[k])
			continue
		if was != "":
			out.append([was, Pal.PENCIL, true])
		if k < then.size():
			out.append(["> " + then[k][0].strip_edges(), Pal.RED.darkened(0.15)])
	return out


## Lines of words down from `at`: [text, colour, struck through?, sign].
func _draw_lines(at: Vector2, lines: Array) -> void:
	var y := at.y
	for line in lines:
		_line(Vector2(at.x, y), line)
		y += 7


## One line: its sign first (orange sword, blue shield, red heart), the words
## after; struck through if so.
func _line(at: Vector2, line: Array) -> void:
	var x := at.x
	var lead_text: String = line[0]
	var pad := Pal.width(lead_text) - Pal.width(lead_text.strip_edges(true, false))
	if line.size() > 3 and line[3] != "":
		_effect_icon(Vector2(x + pad, at.y), line[3])
		x += 7
	_text(Vector2(x, at.y), line[0], line[1])
	if line.size() > 2 and line[2]:
		draw_rect(Rect2(x + pad - 1, at.y + 2, Pal.width(line[0]) - pad + 1, 1), line[1])


## A die find's name: "die:8" a d8, "die:2" a coin.
func _die_name(what: String) -> String:
	var sides := int(what.substr(4))
	return "A coin" if sides == 2 else "A d%d" % sides


## Words with {n} numbers in them, the numbers as they are now (small
## numbers: smaller).
func numbers(text: String) -> String:
	var rx := RegEx.create_from_string("\\{(\\d+)\\}")
	var out := text
	for m in rx.search_all(text):
		out = out.replace(m.get_string(0), str(Rules.sc(int(m.get_string(1)))))
	return out


## An overlay card, described: the row it goes on (or NEW ROW and its
## numbers), what it changes.
func overlay_lines(o: String) -> Array:
	var ov: Dictionary = Data.OVERLAYS[o]
	var ink: Color = ov.color.darkened(0.45)
	var out := []
	if ov.has("adds"):
		var r: Dictionary = ov.adds
		out.append(["NEW ROW", Pal.PENCIL])
		out.append([Data.need_text(r.need), ink])
		out.append([_how_much(r) + _keyword_of(r), ink, false, r.effect])
		for k in r.get("also", {}):
			out.append(["+%d" % Rules.sc(int(r.also[k])), ink, false, k])
		return out
	out.append([Data.need_text(ov.row), Pal.PENCIL])
	var now: Array = game.card.filter(func(x): return x.id == ov.row)  # the row as what you hold makes it
	out.append([(now[0].def.name if not now.is_empty() else Data.STANDARD[ov.row].name).to_upper(), Pal.PENCIL])
	var row_effect: String = now[0].def.effect if not now.is_empty() else Data.STANDARD[ov.row].effect
	if int(ov.get("add", 0)) != 0:
		out.append(["+%d" % Rules.sc(int(ov.add)), ink, false, row_effect])
	if float(ov.get("mult", 0.0)) != 0.0:
		out.append(["+X%s" % ov.mult, ink, false, row_effect])
	if ov.has("target"):
		out.append([Data.TARGET_TEXT[ov.target], ink])
	if ov.has("enchant"):
		out.append(["ENCHANT:", ink])
		for l in Data.ENCHANTS[ov.enchant].lines:
			out.append([l, ink])
	if ov.get("stun", false):
		out.append(["STUN", ink])
	if ov.get("spill", false):
		out.append(["TRAMPLE", ink])
	for k in ov.get("also", {}):
		out.append(["+%d" % Rules.sc(int(ov.also[k])), ink, false, k])
	if game.overlays.has(ov.row) and game.overlays[ov.row] != o:
		out.append(["(REPLACES " + Data.OVERLAYS[game.overlays[ov.row]].name.to_upper() + ")", Pal.PENCIL])
	return out


## " CLEAVE", " PIERCE", " SPLIT" - the name for who it hits (or ""), then
## what else: " STUN", " TRAMPLE".
func _keyword_of(d: Dictionary) -> String:
	var out := ""
	if d.get("split", false):
		out = " SPLIT"
	elif Data.TARGET_TEXT.has(d.get("target", "")):
		out = " " + Data.TARGET_TEXT[d.target]
	return out + _extras_of(d)


func _extras_of(d: Dictionary) -> String:
	return (" STUN" if d.get("stun", false) else "") + (" TRAMPLE" if d.get("spill", false) else "")


func _also_word(k: String) -> String:
	return {"block": "BLOCK", "heal": "HEAL", "damage": "HIT"}.get(k, k.to_upper())


## How much a row does, short: "+3" (the dice plus 3), "X2", "X1.5", or a
## flat "30".
func _how_much(r: Dictionary) -> String:
	var fx := Rules.fixed_amount(r)
	if fx >= 0:
		return str(fx)
	var m := float(r.mult)
	var a := int(r.add)
	if m == 0.0:
		return str(a)
	var t := "" if m == 1.0 else "X" + (str(int(m)) if m == floorf(m) else str(m))
	if a != 0:
		t += "+%d" % a
	return t if t != "" else "X1"


## Something's colour: a piece of equipment's or a charm's.
func _color_of(what: String) -> Color:
	if Data.OVERLAYS.has(what):
		return Data.OVERLAYS[what].color
	if Data.CHARMS.has(what):
		return Data.CHARMS[what].color
	return Data.GEAR[what].color


func _name_of(what: String) -> String:
	if Data.OVERLAYS.has(what):
		return Data.OVERLAYS[what].name
	if Data.CHARMS.has(what):
		return Data.CHARMS[what].name
	return Data.GEAR[what].name + "+".repeat(Rules.level(what, game.upgraded))


## Centred text, broken into lines that fit `w`; returns the y below it.
func _text_wrap(mid_x: float, y: float, s: String, w: float, col: Color) -> float:
	var line := ""
	for word in s.split(" "):
		var t := word if line == "" else line + " " + word
		if Pal.width(t) - 1 > w and line != "":
			_text_mid(mid_x, y, line, col)
			y += 7
			line = word
		else:
			line = t
	_text_mid(mid_x, y, line, col)
	return y + 7


func _draw_finds() -> void:
	for s in slips():
		var r: Rect2 = s[1]
		_paper(r)
		if s[0] == game.reward_pick:
			draw_rect(r.grow(1), Pal.RED, false, 1.0)
		var f: String = s[0]
		var name: String = _die_name(f) if f.begins_with("die:") else _name_of(f)
		var below := _text_wrap(r.get_center().x, r.position.y + 5, name.to_upper(), r.size.x - 4, Pal.INK)
		draw_rect(Rect2(r.position.x + 4, below, r.size.x - 8, 1), Pal.INK)
		var y := below + 5
		if f.begins_with("die:"):
			_text_mid(r.get_center().x, y, "FOR THE RUN", Pal.PENCIL)
			continue
		draw_rect(Rect2(r.position.x + 4, r.position.y + 2, r.size.x - 8, 2), _color_of(f))
		_draw_lines(Vector2(r.position.x + 3, y), item_lines(f))


# ── The equip screen ───────────────────────────────────────────────────────────
# A sheet over the table: your three slots (left hand, right hand, accessory),
# the bag, what the picked item does, and DONE. Tap a bag item to pick it up,
# then a slot to put it there; tap a filled slot (nothing picked) to put its
# item back in the bag.

func equip_rects() -> Dictionary:
	var sheet := _side_sheet()
	var out := {"sheet": sheet, "slots": {}, "bag": []}
	var slot_w := 104.0 if not game.L.upright else floorf((sheet.size.x - 16) / 3.0)
	var slot_h := 24.0
	var i := 0
	for s in Data.SLOTS:
		if game.L.upright:
			out.slots[s] = Rect2(sheet.position.x + 5 + i * (slot_w + 3), sheet.position.y + 22, slot_w, slot_h)
		else:
			out.slots[s] = Rect2(sheet.position.x + 6, sheet.position.y + 22 + i * (slot_h + 4), slot_w, slot_h)
		i += 1
	var bag_x := sheet.position.x + 6.0
	var bag_y := sheet.position.y + (52.0 if game.L.upright else 110.0)
	for k in game.bag.size():
		out.bag.append([game.bag[k], Rect2(bag_x, bag_y + 10 + k * 13, 100, 12)])
	if game.L.upright:
		out.detail = Rect2(sheet.position.x + 112, bag_y + 2, sheet.size.x - 116, 170)
	else:
		out.detail = Rect2(sheet.position.x + 116, sheet.position.y + 22, sheet.size.x - 120, 170)
	out.done = _heading_button(sheet)
	return out


func _tap_equip(p: Vector2) -> void:
	var r := equip_rects()
	if r.done.has_point(p):
		game.done_equipping()
		return
	for b in r.bag:
		if b[1].has_point(p):
			game.picked = "" if game.picked == b[0] else b[0]
			return
	for s in r.slots:
		if r.slots[s].has_point(p):
			if game.picked != "":
				if game.equip(game.picked, s):
					game.picked = ""
			else:
				game.unequip(s)
			return


## What's shown in a slot: its item, or (left hand) the two-handed one.
func _in_slot(s: String) -> String:
	if s == "left" and game.gear.right != "" and Data.GEAR[game.gear.right].slot == "two":
		return game.gear.right
	return game.gear[s]


func _draw_equip() -> void:
	var r := equip_rects()
	_paper(r.sheet)
	_text(r.sheet.position + Vector2(6, 6), "EQUIPMENT", Pal.INK)
	draw_rect(Rect2(r.sheet.position.x + 5, r.sheet.position.y + 14, r.sheet.size.x - 10, 1), Pal.INK)
	var names := {"left": "LEFT HAND", "right": "RIGHT HAND", "accessory": "ACCESSORY"}
	var shown: String = game.picked
	for s in r.slots:
		var rc: Rect2 = r.slots[s]
		var item: String = _in_slot(s)
		var fits: bool = game.picked != "" and game.fits(game.picked, s)
		draw_rect(rc, Pal.PAPER_DARK)
		draw_rect(rc, Pal.RED if fits else Pal.INK, false, 1.0)
		_text(rc.position + Vector2(3, 3), names[s], Pal.PENCIL)
		if item != "":
			draw_rect(Rect2(rc.position + Vector2(3, 12), Vector2(4, 4)), Data.GEAR[item].color)
			_text(rc.position + Vector2(10, 12), _name_of(item).to_upper(), Pal.INK)
			if shown == "":
				shown = item
	_text(Vector2(r.bag.front()[1].position.x if not r.bag.is_empty() else r.slots.left.position.x, (r.bag.front()[1].position.y - 10) if not r.bag.is_empty() else r.slots.accessory.end.y + 6), "BAG" if not r.bag.is_empty() else "BAG: EMPTY", Pal.PENCIL)
	for b in r.bag:
		var rc: Rect2 = b[1]
		if b[0] == game.picked:
			draw_rect(rc, Color(Data.GEAR[b[0]].color, 0.35))
		draw_rect(Rect2(rc.position + Vector2(2, 4), Vector2(4, 4)), Data.GEAR[b[0]].color)
		_text(rc.position + Vector2(9, 4), _name_of(b[0]).to_upper(), Pal.INK)
	if shown != "":  # what it does
		var y: float = r.detail.position.y
		_text(Vector2(r.detail.position.x, y), _name_of(shown).to_upper(), _ink_of(shown))
		y += 9
		_draw_lines(Vector2(r.detail.position.x, y), item_lines(shown))
	draw_rect(r.done, Pal.PAPER_DARK)
	draw_rect(r.done, Pal.INK, false, 1.0)
	_text_mid(r.done.get_center().x, r.done.position.y + 3, "DONE", Pal.INK)


func _draw_menu() -> void:
	var m := _mid()
	var r := Rect2(m.x - 74, m.y - 72, 148, 156)
	_paper(r)
	_text_mid(m.x, m.y - 56, "SCORECARD", Pal.INK, 2)
	draw_rect(Rect2(m.x - 62, m.y - 42, 124, 1), Pal.INK)
	_text_mid(m.x, m.y - 34, "ROLL. KEEP. FILL A BOX.", Pal.PENCIL)
	_text_mid(m.x, m.y - 24, "CLIMB THREE ACTS.", Pal.PENCIL)
	var mb := menu_buttons()
	draw_rect(mb.start, Pal.PAPER_DARK)
	draw_rect(mb.start, Pal.INK, false, 1.0)
	_text_mid(mb.start.get_center().x, mb.start.position.y + 6, "NEW RUN", Pal.INK)

	draw_rect(mb.options, Pal.INK, false, 1.0)
	_text_mid(mb.options.get_center().x, mb.options.position.y + 4, "OPTIONS", Pal.INK)
	_text_mid(mb.update.get_center().x, mb.update.position.y + 4, game.update_label(), Pal.PENCIL)
	_text(Vector2(r.position.x + 4, r.end.y - 9), "V" + game.Update.current(), Pal.PENCIL)


## A gold coin and how much gold.
func _coin(at: Vector2, n: int) -> void:
	draw_circle(at + Vector2(2, 2), 3.0, Pal.GOLD.darkened(0.3))
	draw_circle(at + Vector2(2, 1), 3.0, Pal.GOLD)
	_text(at + Vector2(7, -1), str(n), Pal.INK)


# ── The map ────────────────────────────────────────────────────────────────────
# A sheet of the run: places in floors, dotted paths between them, the boss at
# the top. Where you can go next is ringed in red; tap one to go there.

func _map_sheet() -> Rect2:
	var size := Vector2(game.L.size)
	return Rect2(6, 6, size.x - 12, size.y - 12)


func map_pos(i: int) -> Vector2:
	var sheet := _map_sheet()
	var p: Dictionary = game.places[i]
	var floors: int = Data.MAP.floors
	var lanes: int = Data.MAP.lanes
	var top := sheet.position.y + 32.0
	var bottom := sheet.end.y - 14.0
	var y: float = bottom - (bottom - top) * p.floor / float(floors)
	var x: float = sheet.position.x + 26.0 + (sheet.size.x - 52.0) * p.lane / float(lanes - 1)
	if p.kind == "boss":
		x = sheet.get_center().x
	return Vector2(roundf(x), roundf(y))


func gear_button() -> Rect2:
	var sheet := _map_sheet()
	return Rect2(sheet.position.x + 64, sheet.position.y + 2, 40, 11)  # in the heading


func _tap_map(p: Vector2) -> void:
	if not game.map_lines.is_empty() and erase_button().has_point(p):
		game.map_lines.clear()
		return
	if game.map_peek:  # only looking: BACK closes it
		if gear_button().has_point(p) or not _map_sheet().has_point(p):
			game.map_peek = false
		return
	if gear_button().has_point(p):
		game.picked = ""
		game.mode = "equip"
		return
	for i in game.reachable():
		if map_pos(i).distance_to(p) < 11.0:
			game.travel(i)
			return


func _draw_map() -> void:
	var sheet := _map_sheet()
	_paper(sheet)
	_text(sheet.position + Vector2(6, 6), Data.ACTS[game.act].name, Pal.INK)
	var hp_text := "%d/%d" % [game.hp, game.max_hp]
	_text(Vector2(sheet.end.x - 6 - Pal.width(hp_text) - 30, sheet.position.y + 6), hp_text, Pal.RED)
	_coin(Vector2(sheet.end.x - 26, sheet.position.y + 7), game.gold)
	draw_rect(Rect2(sheet.position.x + 5, sheet.position.y + 14, sheet.size.x - 10, 1), Pal.INK)
	# paths: dotted
	for i in game.places.size():
		for j in game.places[i].next:
			var a := map_pos(i)
			var b := map_pos(j)
			var n := int(a.distance_to(b) / 4.0)
			var walked: bool = game.places[i].get("seen", false) and game.places[j].get("seen", false)
			for k in range(1, n):
				var q := a.lerp(b, k / float(n)).round()
				draw_rect(Rect2(q, Vector2.ONE), Pal.INK if walked else Pal.PAPER_DARK.darkened(0.15))
	var can: Array = game.reachable()
	var t := Time.get_ticks_msec() / 1000.0
	for i in game.places.size():
		var c := map_pos(i)
		var kind: String = game.places[i].kind
		var been: bool = game.places[i].get("seen", false)
		draw_circle(c, 7.0 if kind != "boss" else 10.0, Pal.PAPER if not been else Pal.PAPER_DARK)
		_place_icon(c, kind, Pal.PENCIL if been else Pal.INK)
		if i == game.at:
			draw_arc(c, 9.0 if kind != "boss" else 12.0, 0.0, TAU, 16, Pal.INK, 1.0)
		elif i in can:
			var r := 9.0 + sin(t * 5.0) * 1.0
			draw_arc(c, r if kind != "boss" else r + 3.0, 0.0, TAU, 16, Pal.RED, 1.0)
	draw_rect(gear_button(), Pal.PAPER_DARK)
	draw_rect(gear_button(), Pal.INK, false, 1.0)
	_text_mid(gear_button().get_center().x, gear_button().position.y + 3, "BACK" if game.map_peek else "GEAR", Pal.INK)
	if not game.map_lines.is_empty():
		draw_rect(erase_button(), Pal.PAPER_DARK)
		draw_rect(erase_button(), Pal.INK, false, 1.0)
		_text_mid(erase_button().get_center().x, erase_button().position.y + 3, "ERASE", Pal.INK)
	# what you've drawn on it, in red pencil
	var sheet_r := _map_sheet()
	for line in game.map_lines + ([_to_sheet(_pen)] if _pen_moved and _pen.size() > 1 else []):
		var pts := PackedVector2Array()
		for v in line:
			pts.append((sheet_r.position + v * sheet_r.size).round())
		for k in pts.size() - 1:  # pixel by pixel
			var steps := int(maxf(absf(pts[k + 1].x - pts[k].x), absf(pts[k + 1].y - pts[k].y)))
			for t2 in steps + 1:
				draw_rect(Rect2(pts[k].lerp(pts[k + 1], t2 / maxf(1.0, steps)).round(), Vector2.ONE), Color(0.75, 0.15, 0.1))
	# who waits at the top
	var boss_at := map_pos(game.places.size() - 1)
	var boss_name: String = Data.ENEMIES[game.boss_group()[0][0]].name.to_upper()
	_text(Vector2(boss_at.x + 15, boss_at.y - 2), boss_name, Pal.RED.darkened(0.2))


## A small picture of a place: crossed blades (a fight), a skull (an elite),
## a coin (a shop), a fire (a rest), a crowned head (the boss), a "?" (an event).


func _place_icon(c: Vector2, kind: String, col: Color) -> void:
	match kind:
		"fight":
			for k in 7:
				draw_rect(Rect2(c + Vector2(-3 + k, -3 + k), Vector2.ONE), col)
				draw_rect(Rect2(c + Vector2(3 - k, -3 + k), Vector2.ONE), col)
		"elite":
			draw_circle(c + Vector2(0, -1), 4.0, Pal.RED.darkened(0.1))
			draw_rect(Rect2(c + Vector2(-2, -2), Vector2(1, 2)), Pal.PAPER)
			draw_rect(Rect2(c + Vector2(1, -2), Vector2(1, 2)), Pal.PAPER)
			draw_rect(Rect2(c + Vector2(-2, 3), Vector2(5, 1)), Pal.RED.darkened(0.1))
		"shop":
			draw_circle(c, 4.0, Pal.GOLD)
			draw_rect(Rect2(c + Vector2(-1, -2), Vector2(2, 4)), Pal.GOLD.darkened(0.4))
		"event":
			_text_mid(c.x, c.y - 2, "?", col)
		"rest":
			draw_rect(Rect2(c + Vector2(-4, 3), Vector2(8, 1)), Color(0.45, 0.3, 0.18))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-3, 3), c + Vector2(0, -4), c + Vector2(3, 3)]), Color(0.9, 0.5, 0.15))
			draw_rect(Rect2(c + Vector2(-1, 0), Vector2(2, 3)), Color(1.0, 0.85, 0.4))
		"boss":
			draw_circle(c + Vector2(0, 1), 6.0, Color(0.42, 0.52, 0.3))
			for k in 3:
				draw_rect(Rect2(c + Vector2(-5 + k * 4, -8), Vector2(2, 3)), Pal.GOLD)
			draw_rect(Rect2(c + Vector2(-5, -6), Vector2(11, 2)), Pal.GOLD)


# ── The shop ───────────────────────────────────────────────────────────────────
# A sheet: what's for sale and the price; tap one to see it, again to buy.

var shop_pick := -1


func shop_rects() -> Dictionary:
	var sheet := _side_sheet()
	var rows := []
	for k in game.shop.size():
		rows.append(Rect2(sheet.position.x + 6, sheet.position.y + 22 + k * 13, 104, 12))
	var detail := Rect2(sheet.position.x + 116, sheet.position.y + 22, sheet.size.x - 120, 170)
	if game.L.upright:
		detail = Rect2(sheet.position.x + 6, sheet.position.y + 22 + game.shop.size() * 13 + 6, sheet.size.x - 12, 90)
	return {"sheet": sheet, "rows": rows, "detail": detail, "leave": _heading_button(sheet)}


## The shop's and the equip screen's sheet: beside the scorecard (sideways)
## or above it, drawn up (upright) - so what you pick can be tried on it.
func _side_sheet() -> Rect2:
	if game.L.upright:
		return Rect2(6, 6, 204, 232)
	return Rect2(158, 6, 222, 204)


## A button in a sheet's heading (LEAVE, DONE).
func _heading_button(sheet: Rect2) -> Rect2:
	return Rect2(sheet.position.x + 64, sheet.position.y + 2, 36, 11)


func _shop_name(what: String) -> String:
	if what.begins_with("up:"):
		return "UPGRADE " + Data.GEAR[what.substr(3)].name.to_upper()
	if what.begins_with("die:"):
		return _die_name(what).to_upper()
	return {"mend": "MEND %d" % Rules.sc(Data.MEND)}.get(what, _name_of(what).to_upper() if Data.GEAR.has(what) or Data.CHARMS.has(what) or Data.OVERLAYS.has(what) else what)


func _tap_shop(p: Vector2) -> void:
	var r := shop_rects()
	if r.leave.has_point(p):
		shop_pick = -1
		game.leave_shop()
		return
	for k in r.rows.size():
		if r.rows[k].has_point(p):
			if shop_pick == k:
				game.buy(k)
			shop_pick = k
			return


func _draw_shop() -> void:
	var r := shop_rects()
	_paper(r.sheet)
	_text(r.sheet.position + Vector2(6, 6), "SHOP", Pal.INK)
	_coin(Vector2(r.sheet.end.x - 26, r.sheet.position.y + 7), game.gold)
	draw_rect(Rect2(r.sheet.position.x + 5, r.sheet.position.y + 14, r.sheet.size.x - 10, 1), Pal.INK)
	for k in game.shop.size():
		var s: Array = game.shop[k]
		var rc: Rect2 = r.rows[k]
		if k == shop_pick:
			draw_rect(rc, Color(Pal.GOLD, 0.3))
		var col := Pal.PENCIL if s[2] or game.gold < s[1] else Pal.INK
		if Data.GEAR.has(s[0]) or Data.CHARMS.has(s[0]) or Data.OVERLAYS.has(s[0]) or s[0].begins_with("up:"):
			draw_rect(Rect2(rc.position + Vector2(2, 4), Vector2(4, 4)), _color_of(s[0].trim_prefix("up:")))
		_text(rc.position + Vector2(9, 4), _shop_name(s[0]), col)
		if s[2]:
			_text_right(Vector2(rc.end.x - 2, rc.position.y + 4), "SOLD", Pal.PENCIL)
		else:
			_text_right(Vector2(rc.end.x - 10, rc.position.y + 4), str(s[1]), col)
			draw_circle(rc.position + Vector2(rc.size.x - 5, 6), 2.5, Pal.GOLD)
	if shop_pick >= 0 and shop_pick < game.shop.size():
		var what: String = game.shop[shop_pick][0]
		var y: float = r.detail.position.y
		_text(Vector2(r.detail.position.x, y), _shop_name(what), Pal.INK)
		y += 9
		if what.begins_with("up:"):
			_draw_lines(Vector2(r.detail.position.x, y), upgrade_lines(what.substr(3)))
		elif Data.GEAR.has(what) or Data.CHARMS.has(what) or Data.OVERLAYS.has(what):
			_draw_lines(Vector2(r.detail.position.x, y), item_lines(what))
		elif what.begins_with("die:"):
			_text(Vector2(r.detail.position.x, y), "+" + _die_name(what).to_upper() + " FOR THE RUN", Pal.PENCIL)
		else:
			_text(Vector2(r.detail.position.x, y), "HEAL %d" % Rules.sc(Data.MEND), Pal.PENCIL)
	draw_rect(r.leave, Pal.PAPER_DARK)
	draw_rect(r.leave, Pal.INK, false, 1.0)
	_text_mid(r.leave.get_center().x, r.leave.position.y + 3, "LEAVE", Pal.INK)


# ── Charms ─────────────────────────────────────────────────────────────────────
# Each a little token on the table by your health; one that just did
# something hops.

func _draw_charms() -> void:
	var at: Vector2 = game.L.charms
	var step: Vector2 = game.L.charms_step
	var wrap: int = game.L.charms_wrap
	var across := Vector2(step.y, step.x)  # the next line of them
	for i in game.charms.size():
		var c: String = game.charms[i]
		var p: Vector2 = at + step * (i % wrap) + across * (i / wrap)
		if game.charm_kick.get(c, 0.0) > 0.0:
			p.y -= roundf(sin(game.charm_kick[c] / 0.4 * PI) * 3.0)
		_charm_token(p, c)


func _charm_token(p: Vector2, c: String) -> void:
	var col: Color = Data.CHARMS[c].color
	draw_circle(p + Vector2(1, 1), 4.0, Pal.SHADOW)
	draw_circle(p, 4.0, col)
	var ink := col.darkened(0.55)
	match c:
		"mending":
			draw_rect(Rect2(p + Vector2(-1, -2), Vector2(1, 4)), Pal.PAPER)
			draw_rect(Rect2(p + Vector2(-2, -1), Vector2(4, 1)), Pal.PAPER)
		"whetstone":
			draw_rect(Rect2(p + Vector2(-2, -1), Vector2(4, 2)), ink)
		"iron_ring":
			draw_arc(p, 2.0, 0.0, TAU, 8, ink, 1.0)
		"gambler":
			draw_rect(Rect2(p + Vector2(-2, -2), Vector2(4, 4)), Pal.PAPER)
			draw_rect(Rect2(p + Vector2(-1, -1), Vector2(1, 1)), ink)
			draw_rect(Rect2(p + Vector2(0, 0), Vector2(1, 1)), ink)
		"knot":
			draw_arc(p + Vector2(-1, 0), 1.5, 0.0, TAU, 6, ink, 1.0)
			draw_arc(p + Vector2(1, 0), 1.5, 0.0, TAU, 6, ink, 1.0)
		"snake_eyes":
			draw_rect(Rect2(p + Vector2(-2, -1), Vector2(1, 1)), Pal.RED)
			draw_rect(Rect2(p + Vector2(1, -1), Vector2(1, 1)), Pal.RED)


# ── A rest stop ────────────────────────────────────────────────────────────────
# A sheet with two choices: REST (heal) or UPGRADE - then the things you could
# make +, each with what it would be. Tap one to see it, again to upgrade it.

var rest_pick := ""


func rest_rects() -> Dictionary:
	var sheet := _map_sheet()
	var out := {"sheet": sheet, "rest": Rect2(sheet.position.x + 6, sheet.position.y + 22, 110, 18), "items": []}
	var list: Array = game.upgradable()
	for k in list.size():
		out.items.append([list[k], Rect2(sheet.position.x + 6, sheet.position.y + 62 + k * 13, 110, 12)])
	out.detail = Rect2(sheet.position.x + 124, sheet.position.y + 22, sheet.size.x - 130, 170)
	if game.L.upright:
		out.detail = Rect2(sheet.position.x + 6, sheet.position.y + 66 + list.size() * 13, sheet.size.x - 12, 170)
	return out


func _tap_rest(p: Vector2) -> void:
	var r := rest_rects()
	if r.rest.has_point(p):
		rest_pick = ""
		game.rest_heal()
		return
	for it in r.items:
		if it[1].has_point(p):
			if rest_pick == it[0]:
				rest_pick = ""
				game.upgrade(it[0])
			else:
				rest_pick = it[0]
			return


func _draw_rest() -> void:
	var r := rest_rects()
	_paper(r.sheet)
	_text(r.sheet.position + Vector2(6, 6), "A REST STOP", Pal.INK)
	var hp_text := "%d/%d" % [game.hp, game.max_hp]
	_text(Vector2(r.sheet.end.x - 6 - Pal.width(hp_text), r.sheet.position.y + 6), hp_text, Pal.RED)
	draw_rect(Rect2(r.sheet.position.x + 5, r.sheet.position.y + 14, r.sheet.size.x - 10, 1), Pal.INK)
	draw_rect(r.rest, Pal.PAPER_DARK)
	draw_rect(r.rest, Pal.INK, false, 1.0)
	_text_mid(r.rest.get_center().x, r.rest.position.y + 7, "REST: HEAL %d" % int(ceil(game.max_hp * Data.REST)), Pal.INK)
	_text(Vector2(r.rest.position.x, r.rest.end.y + 10), "OR UPGRADE:" if not r.items.is_empty() else "NOTHING TO UPGRADE", Pal.PENCIL)
	for it in r.items:
		var rc: Rect2 = it[1]
		if it[0] == rest_pick:
			draw_rect(rc, Color(Data.GEAR[it[0]].color, 0.35))
		draw_rect(Rect2(rc.position + Vector2(2, 4), Vector2(4, 4)), Data.GEAR[it[0]].color)
		_text(rc.position + Vector2(9, 4), Data.GEAR[it[0]].name.to_upper(), Pal.INK)
	if rest_pick != "":
		var y: float = r.detail.position.y
		var lv := Rules.level(rest_pick, game.upgraded)
		_text(Vector2(r.detail.position.x, y), Data.GEAR[rest_pick].name.to_upper() + "+".repeat(lv) + " > " + Data.GEAR[rest_pick].name.to_upper() + "+".repeat(lv + 1), _ink_of(rest_pick))
		y += 9
		_draw_lines(Vector2(r.detail.position.x, y), upgrade_lines(rest_pick))


# ── The stage: the enemies, standing ──────────────────────────────────────────
# Above the table: a wall, a floor, and each enemy a standee - a card on a
# stand - the back row higher up and smaller, behind the front. Along the
# bottom (the strip, always showing) a plate for each: what it'll do next
# and its health. The one you've picked is ringed in red.

func _col_x(i: int) -> float:
	var span: Vector2 = game.L.stage_x
	return roundf(span.x + (span.y - span.x) * [0.18, 0.5, 0.82][i % 3])


## An enemy's card (standing at the table's end), on screen.
func standee(i: int) -> Rect2:
	if game.L.get("flat", false):
		return _flat_card(i)
	if game.stage != null and game.stage.has_card(i):
		return game.stage.card_rect(i)
	return Rect2()


## The plates along the table's far edge show looking down (looking up, the
## cards say it all).
func _plates_shown() -> bool:
	return game.look < 0.5 and not game.L.get("flat", false)


## ALL IN VIEW: an enemy's card along the top of the screen (the back row's
## peek out above the front's).
func _flat_card(i: int) -> Rect2:
	var front := i < 3
	var h: float = float(game.L.stage_h)
	var size := Vector2(56, 66) if front else Vector2(48, 56)
	if game.L.upright:
		size = Vector2(62, 76) if front else Vector2(52, 62)
	var foot: float = h - 3.0 if front else 8.0 + size.y
	return Rect2(roundf(_col_x(i) - size.x * 0.5), foot - size.y, size.x, size.y)


## ALL IN VIEW: the wall the enemies stand against, the table's far edge,
## and their cards (back row first).
func _draw_flat_stage() -> void:
	var w: float = game.L.size.x
	var h: float = float(game.L.stage_h)
	var wall: Color = Color(0.2, 0.15, 0.13) * Data.ACTS[game.act].wall * 1.6
	draw_rect(Rect2(0, 0, w, h - 10), wall)
	for k in range(4, int(h) - 10, 7):
		draw_rect(Rect2(0, k, w, 1), wall.darkened(0.25))
	draw_rect(Rect2(0, h - 10, w, 10), Color(0.3, 0.19, 0.12))
	draw_rect(Rect2(0, h - 1, w, 1), Pal.SHADOW)
	for i in [3, 4, 5, 0, 1, 2]:
		if not game.alive(i):
			continue
		var e: Dictionary = game.enemies[i]
		var r := _flat_card(i)
		if e.shake > 0.0:
			r.position.x += roundf(sin(e.shake * 60.0) * 2.0)
		r.position.y += roundf(_lunge(i) * 6.0)
		draw_rect(Rect2(r.position.x + r.size.x * 0.5 - 8, r.end.y - 2, 16, 4), Color(0.22, 0.14, 0.09))  # its holder
		_enemy_card(r, e, i)
		if i == game.target and game.mode == "fight":
			draw_rect(r.grow(1), Pal.RED, false, 1.0)
		if i in will_hit():
			var a := 0.45 + 0.45 * sin(Time.get_ticks_msec() / 110.0)
			draw_rect(r.grow(3), Color(Pal.RED, a), false, 2.0)
		if game.mode == "fight":
			_intent_badge(r, i)


## A plate along the strip, on screen: the back row's above the front's.
func plate(i: int) -> Rect2:
	var y: float = stage_bottom() - (14.0 if i < 3 else 28.0)
	return Rect2(_col_x(i) - 22, y, 44, 12)


## The enemy at a point on the stage (its standee or its plate), or -1.
func enemy_at(p: Vector2) -> int:
	for i in [0, 1, 2, 3, 4, 5]:
		if game.alive(i) and _plates_shown() and plate(i).grow(1).has_point(p):
			return i
	for i in [0, 1, 2, 3, 4, 5]:  # the front row stands in front
		if game.alive(i) and standee(i).has_point(p):
			return i
	return -1


## The stage itself is 3D (stage.gd); drawn here: the plates along the
## table's far edge, looking down.
func _draw_stage() -> void:
	if game.L.get("flat", false):
		_draw_flat_stage()
		return
	if game.mode == "fight" and game.look > 0.3:  # the standing cards' tags
		for i in [3, 4, 5, 0, 1, 2]:
			if game.alive(i) and game.stage != null and game.stage.has_card(i):
				_intent_badge(standee(i), i)
	if not _plates_shown():
		return
	for i in 6:
		if game.alive(i):
			_draw_plate(i)


## One enemy's card face, filling this (small) viewport: the card, and when
## it's picked a red edge and a "+" (tap again to open it up); a pulsing red
## edge when the box picked on the scorecard would hit it.
func _draw_face() -> void:
	if not game.alive(face_of):
		return
	var r := Rect2(Vector2.ZERO, size)
	_enemy_card(r, game.enemies[face_of], face_of)
	if face_of == game.target and game.mode == "fight":
		draw_rect(r.grow(-1), Pal.RED, false, 2.0)
	if face_of in will_hit():
		var a := 0.45 + 0.45 * sin(Time.get_ticks_msec() / 110.0)
		draw_rect(r.grow(-4), Color(Pal.RED, a), false, 2.0)


## An enemy as a card, Magic style: a dark frame, its name along the top, a
## small picture box (the figure leans out over its top and sides), a line
## saying what it'll do next, and its health in a box in the bottom corner.
func _enemy_card(r: Rect2, e: Dictionary, i: int) -> void:
	# u: texels per pixel of the 2D art (a standing card's face is painted
	# finer: its name, what it'll do and its health at the art's pixel size,
	# the rest at half that)
	var u := 2 if face_of >= 0 else 1
	var frame := Color(0.17, 0.13, 0.11)
	draw_rect(Rect2(r.position + Vector2(2, 2), r.size), Pal.SHADOW)
	draw_rect(r, frame)
	var inner := r.grow(-2 * u)
	draw_rect(inner, Pal.PAPER)
	var small: bool = r.size.x < 54.0
	# the top bar: its name (what it'll do next is a tag on the corner)
	var bar := Rect2(inner.position + Vector2(u, u), Vector2(inner.size.x - 2 * u, 8 * u))
	# the picture box, and the figure leaning out of it
	var art := Rect2(inner.position.x + 3 * u, bar.end.y + 6 * u, inner.size.x - 6 * u, r.size.y * (0.34 if small else 0.36))
	draw_rect(art.grow(u), frame)
	draw_rect(art, Color(0.32, 0.27, 0.24))
	var k: float = art.size.x / 38.0  # bigger than the box: it leans out over the top and sides
	if face_of >= 0:
		k = floorf(k)  # whole texels
	draw_set_transform(art.get_center() + Vector2(0, -art.size.y * 0.3), 0.0, Vector2(k, k))
	_portrait(Rect2(-34, -26, 68, 52), e.kind)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(inner.position, Vector2(inner.size.x, bar.end.y - inner.position.y + 2 * u)), Pal.PAPER)  # the bar over what leans out
	draw_rect(bar, Pal.PAPER_DARK)
	_text(bar.position + Vector2(2, 2) * u, fit_name(e.def.name, (bar.size.x - 3 * u) / u), Pal.INK, u)
	# the text box (covering what hangs off the picture's bottom): what it
	# can do - all its blows and blocks, and anything special
	var low := Rect2(inner.position.x, art.end.y + u, inner.size.x, inner.end.y - art.end.y - u)
	draw_rect(low, Pal.PAPER)
	draw_rect(Rect2(art.position.x - u, art.end.y, art.size.x + 2 * u, u), frame)
	var w: float = low.size.x - 5 * u
	var lines := stat_lines(e)
	var y0: float = low.position.y + 3 * u
	var room := int((r.end.y - 11 * u - 1 - y0) / 7.0)  # lines that fit above the health box
	for li in mini(room, lines.size()):
		var t: String = lines[li][0]
		if Pal.width(t) - 1 > w:
			t = fit_name(t, w)
		_text(Vector2(low.position.x + 3 * u, y0 + li * 7), t, lines[li][1])
	if lines.size() > room:  # more than fits: open the card to read it all
		_text(Vector2(low.position.x + 3 * u, r.end.y - 9 * u), "...", Pal.PENCIL)
	if e.block > 0:
		_shield(Vector2(r.position.x + 4 * u + (14 if lines.size() > room else 0), r.end.y - 11 * u), e.block)
	# health: a box in the bottom-right corner, like a Magic card's
	var hp_text := "%d/%d" % [maxi(0, e.hp), e.max_hp]
	var hw := Pal.width(hp_text, u)
	var box := Rect2(r.end.x - hw - 6 * u, r.end.y - 11 * u, hw + 5 * u, 10 * u)
	draw_rect(box, frame)
	draw_rect(box.grow(-u), Pal.PAPER_DARK)
	_text(box.position + Vector2(3, 3) * u, hp_text, Pal.RED.darkened(0.15), u)
	if i >= 0 and i == game.target and game.mode == "fight":  # picked: a red "+" by its health (tap again to open it)
		var m := Vector2(box.position.x - 9 * u, box.position.y + u)
		draw_rect(Rect2(m, Vector2(7, 7) * u), Pal.RED)
		draw_rect(Rect2(m + Vector2(3, 1) * u, Vector2(1, 5) * u), Pal.PAPER)
		draw_rect(Rect2(m + Vector2(1, 3) * u, Vector2(5, 1) * u), Pal.PAPER)


## What an enemy does, as lines for its card: its blows (ATK 5 7), its
## blocks (BLK 6), anything special (GROWS +2), where it stands.
func stat_lines(e: Dictionary) -> Array:
	var atk := []
	var blk := []
	var out := []
	var moves: Array = game.moves_of(e)
	for m in moves:
		match m[0]:
			"attack":
				var t := str(m[1] + e.grow) + ("X%d" % m[2] if m.size() > 2 else "")
				if not t in atk:
					atk.append(t)
			"block":
				if not str(m[1]) in blk:
					blk.append(str(m[1]))
	if not atk.is_empty():
		out.append(["ATK " + " ".join(atk), Pal.RED.darkened(0.2)])
	if not blk.is_empty():
		out.append(["BLK " + " ".join(blk), BLUE.darkened(0.2)])
	var seen := []
	for m in moves:  # anything special, each once
		if m[0] in ["attack", "block"] or m[0] in seen:
			continue
		seen.append(m[0])
		var w := move_word(e, m)
		out.append([("GROWS +%d" % m[1]) if m[0] == "grow" else w[0], w[1]])
	if e.def.has("thorns"):
		out.append(["THORNS %d" % Rules.sc(int(e.def.thorns)), Pal.RED.darkened(0.3)])
	if e.def.has("rage") and not e.get("raged", false):
		out.append(["RAGES AT 1/2", Pal.RED.darkened(0.3)])
	if e.grow > 0:
		out.append(["GROWN +%d" % e.grow, PURPLE.darkened(0.2)])
	return out


const BLUE := Color(0.3, 0.45, 0.65)
## The three effects' colours and signs: an orange sword (damage), a blue
## shield (block), a red heart (heal).
const DMG := Color(0.88, 0.48, 0.12)
const EFFECT_COLOR := {"damage": DMG, "block": Color(0.3, 0.45, 0.65), "heal": Color(0.8, 0.18, 0.18)}
## What the stranger moves mean, for an enemy's big card.
const MOVE_MEANS := {
	"grow": "GROWS: ITS HITS GET STRONGER",
	"heal": "HEALS: THE MOST HURT OF THEM",
	"rally": "RALLY: THE OTHERS HIT HARDER",
	"shield": "SHIELDS: THE OTHERS BLOCK",
	"summon": "SUMMONS: ONE MORE JOINS",
	"poison": "POISON: YOU LOSE IT EACH TURN",
	"freeze": "FREEZE: DICE STUCK ON 1",
	"steal": "STEAL ROLL: ONE LESS NEXT TURN",
	"seal": "SEALS: BOXES SHUT NEXT TURN",
	"flee": "FLEES: OFF WITH YOUR GOLD",
}
const PURPLE := Color(0.55, 0.35, 0.6)
const GREEN := Color(0.35, 0.6, 0.3)
const VENOM := Color(0.45, 0.6, 0.15)
const ICE := Color(0.35, 0.6, 0.8)
const THIEF := Color(0.8, 0.5, 0.15)
const SEAL := Color(0.6, 0.22, 0.15)
const GREY := Color(0.42, 0.4, 0.38)


## What a move says (on a card's top bar, the big card, its text box) and
## its colour.
func move_word(e: Dictionary, m: Array) -> Array:
	match m[0]:
		"attack":
			return ["HITS %d" % (m[1] + e.get("grow", 0)) + (" X%d" % m[2] if m.size() > 2 else ""), DMG.darkened(0.25)]
		"block":
			return ["BLOCKS %d" % m[1], BLUE.darkened(0.2)]
		"grow":
			return ["GROWS %d" % m[1], PURPLE.darkened(0.2)]
		"heal":
			return ["HEALS %d" % m[1], Color(0.8, 0.18, 0.18)]
		"rally":
			return ["RALLY +%d" % m[1], PURPLE.darkened(0.2)]
		"shield":
			return ["SHIELDS %d" % m[1], BLUE.darkened(0.2)]
		"summon":
			return ["SUMMONS", GREY.darkened(0.2)]
		"poison":
			return ["POISON %d" % m[1], VENOM.darkened(0.2)]
		"freeze":
			return ["FREEZE %d" % m[1], ICE.darkened(0.2)]
		"steal":
			return ["STEAL ROLL", THIEF.darkened(0.2)]
		"seal":
			return ["SEALS %d" % m[1], SEAL]
		"flee":
			return ["FLEES", Pal.GOLD.darkened(0.3)]
	return [str(m[0]).to_upper(), Pal.INK]


## The number on a plate for a move ("" for none).
func _move_number(e: Dictionary, m: Array) -> String:
	match m[0]:
		"attack":
			return str(m[1] + e.grow) + ("X%d" % m[2] if m.size() > 2 else "")
		"rally", "grow":
			return "+%d" % m[1]
		"steal":
			return "-%d" % m[1]
		"summon", "flee":
			return ""
	return str(m[1])


## What enemy i will do next, Slay the Spire style: a dark tag sticking out
## of its card's top-right corner - a sign and how much. It bobs gently; a
## blow on its way pulses red round the edge.
func _intent_badge(r: Rect2, i: int) -> void:
	var e: Dictionary = game.enemies[i]
	var m: Array = game.intent(i)
	var col: Color = move_word(e, m)[1].lightened(0.35)
	var num := _move_number(e, m)
	if e.get("stunned", false):  # stunned: it'll skip its turn
		m = ["stun"]
		col = Color(0.95, 0.8, 0.25)
		num = ""
	var w := 12 + (Pal.width(num) if num != "" else 0)
	var bob := roundf(sin(Time.get_ticks_msec() / 320.0 + i * 1.7))
	var b := Rect2(roundf(r.end.x - w + 4), roundf(r.position.y - 7 + bob), w, 11)
	draw_rect(Rect2(b.position + Vector2(1, 1), b.size), Pal.SHADOW)
	draw_rect(b, Color(0.12, 0.1, 0.09))
	var edge := col
	if m[0] == "attack":
		edge = Color(Pal.RED, 0.55 + 0.45 * sin(Time.get_ticks_msec() / 150.0))
	draw_rect(b, edge, false, 1.0)
	_big_icon(b.position + Vector2(2, 2), m[0], col)
	if num != "":
		_text(b.position + Vector2(10, 3), num, Pal.PAPER)


## 7x7 signs for the intent tags.
const BIG_ICONS := {
	"attack": [".....##", "....###", "...###.", "#.###..", ".###...", ".##....", "#..#..."],
	"block": ["#######", "#######", "#######", "#######", ".#####.", "..###..", "...#..."],
	"grow": ["..###..", "..###..", "#######", "#######", "#######", "..###..", "..###.."],
	"heal": [".##.##.", "#######", "#######", "#######", ".#####.", "..###..", "...#..."],
	"poison": ["...#...", "..###..", "..###..", ".#####.", ".#####.", ".#####.", "..###.."],
	"freeze": ["#..#..#", ".#.#.#.", "..###..", "#######", "..###..", ".#.#.#.", "#..#..#"],
	"seal": ["##...##", "###.###", ".#####.", "..###..", ".#####.", "###.###", "##...##"],
	"coin": ["..###..", ".#####.", "#######", "#######", "#######", ".#####.", "..###.."],
	"summon": [".#####.", "#######", "#..#..#", "#######", ".#####.", ".#.#.#.", "......."],
	"stun": ["#..#..#", ".#.#.#.", "..###..", "###.###", "..###..", ".#.#.#.", "#..#..#"],
}


func _big_icon(at: Vector2, kind: String, col: Color) -> void:
	var key: String = {"shield": "block", "rally": "grow", "steal": "coin", "flee": "coin"}.get(kind, kind)
	var rows: Array = BIG_ICONS.get(key, BIG_ICONS.grow)
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == "#":
				draw_rect(Rect2(at + Vector2(x, y), Vector2.ONE), col if key != "coin" else Pal.GOLD)


## A tiny sign of what a move does, for the plates.
func _move_icon(ic: Vector2, kind: String, col: Color) -> void:
	match kind:
		"attack":
			for k in 4:
				draw_rect(Rect2(ic + Vector2(-1 + k, 1 - k), Vector2(1, 1)), col)
		"block", "shield":
			draw_rect(Rect2(ic + Vector2(-1, -2), Vector2(4, 3)), col)
			draw_rect(Rect2(ic + Vector2(0, 1), Vector2(2, 1)), col)
		"grow", "rally":
			draw_rect(Rect2(ic + Vector2(1, -3), Vector2(1, 5)), col)
			draw_rect(Rect2(ic + Vector2(0, -2), Vector2(3, 1)), col)
		"heal", "summon":
			draw_rect(Rect2(ic + Vector2(1, -2), Vector2(1, 5)), col)
			draw_rect(Rect2(ic + Vector2(-1, 0), Vector2(5, 1)), col)
		"poison":
			draw_rect(Rect2(ic + Vector2(1, -3), Vector2(1, 1)), col)
			draw_rect(Rect2(ic + Vector2(0, -2), Vector2(3, 2)), col)
			draw_rect(Rect2(ic + Vector2(-1, 0), Vector2(5, 2)), col)
		"freeze":
			draw_rect(Rect2(ic + Vector2(1, -3), Vector2(1, 5)), col)
			draw_rect(Rect2(ic + Vector2(-1, -1), Vector2(5, 1)), col)
			draw_rect(Rect2(ic + Vector2(0, -2), Vector2(1, 1)), col)
			draw_rect(Rect2(ic + Vector2(2, 0), Vector2(1, 1)), col)
		"seal":
			for k in 4:
				draw_rect(Rect2(ic + Vector2(-1 + k, -2 + k), Vector2(1, 1)), col)
				draw_rect(Rect2(ic + Vector2(2 - k, -2 + k), Vector2(1, 1)), col)
		"steal", "flee":
			draw_circle(ic + Vector2(1, -1), 2.0, Pal.GOLD)


## A name cut down to fit a width: vowels dropped (after the first letter),
## then the end lopped off with a stop. SKELETON -> SKLTN.
static func fit_name(n: String, w: float) -> String:
	var s := n.to_upper()
	if Pal.width(s) - 1 <= w:
		return s
	var short := s.substr(0, 1)
	for ch in s.substr(1):
		if not ch in "AEIOU ":
			short += ch
	if Pal.width(short) - 1 <= w:
		return short
	while short.length() > 1 and Pal.width(short + ".") - 1 > w:
		short = short.substr(0, short.length() - 1)
	return short + "."



func _draw_plate(i: int) -> void:
	var e: Dictionary = game.enemies[i]
	var r := plate(i)
	r.position.y += roundf(_lunge(i) * 3.0)
	var picked: bool = i == game.target and game.mode == "fight"
	var reach: bool = i in game.reachable_enemies()
	_paper(r, Pal.PAPER if reach else Pal.PAPER_DARK)
	if picked:
		draw_rect(r.grow(1), Pal.RED, false, 1.0)
		_pick_mark(Vector2(r.position.x - 4, r.get_center().y))
	if i in will_hit():
		var a := 0.45 + 0.45 * sin(Time.get_ticks_msec() / 110.0)
		draw_rect(r.grow(2), Color(Pal.RED, a), false, 1.0)
	if game.mode == "fight":
		var m: Array = game.intent(i)
		var col: Color = move_word(e, m)[1]
		_move_icon(r.position + Vector2(4, 6), m[0], col)
		_text(r.position + Vector2(9, 4), _move_number(e, m), col)
	var frac: float = clampf(float(e.hp) / float(e.max_hp), 0.0, 1.0)
	_text_right(Vector2(r.end.x - 2, r.position.y + 3), str(maxi(0, e.hp)), Pal.RED.darkened(0.1))  # its health, as a number
	draw_rect(Rect2(r.position.x + 20, r.end.y - 3, 22, 1), Pal.PAPER_DARK.darkened(0.15))
	draw_rect(Rect2(r.position.x + 20, r.end.y - 3, roundf(22 * frac), 1), Pal.RED)
	if e.block > 0:
		draw_rect(Rect2(r.position.x + 20, r.position.y + 9, 3, 2), Color(0.3, 0.45, 0.65))


## Who the box picked on the card would hit (none if it isn't a damage box).
func will_hit() -> Array:
	if game.mode == "fight" and game.pending_blow > 0:  # the second blow: any of them
		return game.reachable_enemies()
	if game.mode != "fight" or game.selected == "":
		return []
	var e: Dictionary = game._entry(game.selected)
	if e.is_empty() or game.box_effect(e) != "damage":
		return []
	if game.symbol_mode and not game.aiming():  # its dice still to tap
		return []
	return game.reachable_enemies()  # any of them can be tapped to take it


## A little red pointer at the picked enemy's plate.
func _pick_mark(tip: Vector2) -> void:
	tip = tip.round()
	for k in 3:
		draw_rect(Rect2(tip + Vector2(-3 + k, -k), Vector2(1, k * 2 + 1)), Pal.RED)


# ── The swap button and the blows ──────────────────────────────────────────────

## The arrow at the top right: up to the enemies, or down to the table.
func _draw_swap() -> void:
	var r: Rect2 = game.L.swap
	_paper(r)
	var up: bool = game.look < 0.5  # at the table: the arrow points up to them
	var c := r.get_center().round()
	for k in 5:
		var y := -3 + k if up else 3 - k
		draw_rect(Rect2(c + Vector2(-k, y - 2), Vector2(k * 2 + 1, 1)), Pal.INK)
	draw_rect(Rect2(c + Vector2(-1, (1 if up else -7)), Vector2(3, 6)), Pal.INK)


## How far into a lunge enemy i is (0..1..0), or 0.
func _lunge(i: int) -> float:
	for a in game.anims:
		if a[0] == "lunge" and a[1] == i:
			return sin((1.0 - a[2] / game.ANIM_TIME) * PI)
	return 0.0


## Your blows (white slashes across the one hit, on its card and its plate)
## and theirs (red claw marks across your health, and a red edge).
func _draw_anims() -> void:
	for a in game.anims:
		var k: float = 1.0 - a[2] / game.ANIM_TIME  # 0 -> 1
		match a[0]:
			"slash":
				_slash(standee(a[1]), k, Color(1, 1, 1))
				if _plates_shown():
					_slash(plate(a[1]).grow(2), k, Color(1, 1, 1))
			"claw":
				var you: Rect2 = game.L.you
				you.position.y += shift_at(you.get_center().y)
				_slash(you.grow(4), k, Pal.RED)
				var edge := Color(Pal.RED, 0.35 * (1.0 - k))
				var size := Vector2(game.L.size)
				draw_rect(Rect2(0, 0, size.x, 3), edge)
				draw_rect(Rect2(0, size.y - 3, size.x, 3), edge)
				draw_rect(Rect2(0, 0, 3, size.y), edge)
				draw_rect(Rect2(size.x - 3, 0, 3, size.y), edge)


## Three diagonal strokes drawn across r as k goes 0 -> 1 (then fading).
func _slash(r: Rect2, k: float, col: Color) -> void:
	var grow := clampf(k * 2.0, 0.0, 1.0)
	var fade := clampf(2.0 - k * 2.0, 0.0, 1.0)
	for j in 3:
		var off := (j - 1) * 6.0
		var a := Vector2(r.position.x + r.size.x * 0.15 + off, r.position.y + r.size.y * 0.15)
		var b := Vector2(r.end.x - r.size.x * 0.15 + off, r.end.y - r.size.y * 0.15)
		draw_line(a.round(), a.lerp(b, grow).round(), Color(col, fade), 1.0)


## Once the dice stop, a number die (not the d6s, with their pips) shows its
## number big on its top face, so it reads at a glance.
func _draw_big_numbers() -> void:
	if game.table.state != "idle" or not game.rolled:
		return
	for i in game.table.dice.size():
		var d = game.table.dice[i]
		if d.sides == 6 or d.sides == 2:  # pips read as they are
			continue
		var txt := str(game._value(i))
		var body := _die_colour(d)
		if game.table.spent.has(d):
			body = body.darkened(0.55)
		elif game.table.lifted.has(d):
			body = Color(1.0, 0.88, 0.45) * body
		# the face it shows, painted over whole, the number big in its middle
		var pts := PackedVector2Array()
		var mid := Vector2.ZERO
		for p3 in d.top_face_points():
			var p: Vector2 = game.table.screen(p3).round()
			pts.append(p)
			mid += p
		mid /= pts.size()
		draw_colored_polygon(pts, body.lightened(0.05))
		var ring := pts.duplicate()
		ring.append(pts[0])
		draw_polyline(ring, body.darkened(0.3), 1.0)
		var ink := Pal.INK if body.get_luminance() > 0.5 else Pal.PAPER
		var sc := 2 if txt.length() == 1 or d.sides >= 12 else 1
		_text_mid(mid.x, roundf(mid.y - 2.5 * sc), txt, ink, sc)


## An enemy's card opened up big over everything: its whole name, its
## picture, every move it makes in order (the next one marked), its health,
## block and growth. Any tap closes it.
func _draw_expanded(i: int) -> void:
	var e: Dictionary = game.enemies[i]
	var size := Vector2(game.L.size)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45))
	var cw := minf(170.0, size.x - 20.0)
	var ch := minf(200.0, size.y - 16.0)
	var r := Rect2(roundf((size.x - cw) * 0.5), roundf((size.y - ch) * 0.5), cw, ch)
	var frame := Color(0.17, 0.13, 0.11)
	draw_rect(Rect2(r.position + Vector2(3, 3), r.size), Pal.SHADOW)
	draw_rect(r, frame)
	var inner := r.grow(-3)
	draw_rect(inner, Pal.PAPER)
	_text_mid(inner.get_center().x, inner.position.y + 4, e.def.name.to_upper(), Pal.INK, 2)
	var art := Rect2(inner.position.x + 8, inner.position.y + 18, inner.size.x - 16, ch * 0.32)
	draw_rect(art.grow(1), frame)
	draw_rect(art, Color(0.32, 0.27, 0.24))
	var k: float = art.size.y / 44.0
	draw_set_transform(art.get_center() + Vector2(0, -art.size.y * 0.12), 0.0, Vector2(k, k))
	_portrait(Rect2(-34, -26, 68, 52), e.kind)
	draw_set_transform(Vector2.ZERO)
	var y := art.end.y + 6
	var x := inner.position.x + 8
	var hp_text := "HEALTH %d/%d" % [maxi(0, e.hp), e.max_hp]
	_text(Vector2(x, y), hp_text, Pal.RED.darkened(0.15))
	if e.block > 0:
		_shield(Vector2(inner.end.x - 30, y - 1), e.block)
	y += 10
	_text(Vector2(x, y), "IN TURN:", Pal.PENCIL)
	y += 8
	var moves: Array = game.moves_of(e)
	var next: int = e.move % moves.size()
	for j in moves.size():
		var mw := move_word(e, moves[j])
		if j == next:
			_pick_mark(Vector2(x + 2, y + 2))
		_text(Vector2(x + 6, y), mw[0], mw[1])
		y += 8
	y += 2
	if e.get("stunned", false):
		_text(Vector2(x, y), "STUNNED: SKIPS ITS NEXT TURN", Color(0.7, 0.55, 0.1))
		y += 8
	if e.def.has("thorns"):
		_text(Vector2(x, y), "THORNS %d: HIT IT, TAKE %d" % [Rules.sc(int(e.def.thorns)), Rules.sc(int(e.def.thorns))], Pal.RED.darkened(0.3))
		y += 8
	if e.def.has("rage") and not e.raged:
		_text(Vector2(x, y), "AT HALF HEALTH IT RAGES", Pal.RED.darkened(0.3))
		y += 8
	var said := []
	for m in moves:  # what its stranger moves mean
		var mk: String = m[0]
		if mk in said or not MOVE_MEANS.has(mk):
			continue
		said.append(mk)
		_text(Vector2(x, y), MOVE_MEANS[mk], Pal.PENCIL)
		y += 7
	if e.grow > 0:
		_text(Vector2(x, y), "GROWN +%d" % e.grow, PURPLE.darkened(0.2))
		y += 8
	_text(Vector2(x, inner.end.y - 9), "BACK ROW" if i >= 3 else "FRONT ROW", Pal.PENCIL)


# ── The map, open any time; drawing on it ──────────────────────────────────────

var _pen_id := -1  # a finger on the map: drawn, or (hardly moving) a tap
var _pen := PackedVector2Array()
var _pen_moved := false


func _map_shown() -> bool:
	return game.mode == "map" or game.map_peek


## The MAP button: in a fight where the layout puts it, on a sheet (shop,
## rest, event) in its heading.
func map_button() -> Rect2:
	if game.mode in ["fight", "reward"]:
		return game.L.get("map_btn", Rect2())
	if game.mode in ["shop", "rest", "event"]:
		var sheet := _side_sheet() if game.mode == "shop" else _map_sheet()
		return Rect2(sheet.position.x + 108, sheet.position.y + 2, 24, 11)
	return Rect2()


func erase_button() -> Rect2:
	var sheet := _map_sheet()
	return Rect2(sheet.position.x + 124, sheet.position.y + 2, 26, 11)


func _draw_map_button() -> void:
	var r := map_button()
	if r.size.x <= 0 or game.map_peek or game.expanded >= 0:
		return
	_paper(r)
	var c := r.get_center().round()  # a folded map: three panels, a red route
	draw_rect(Rect2(c + Vector2(-6, -4), Vector2(12, 8)), Color(0.85, 0.8, 0.65))
	draw_rect(Rect2(c + Vector2(-2, -4), Vector2(1, 8)), Pal.PENCIL)
	draw_rect(Rect2(c + Vector2(2, -4), Vector2(1, 8)), Pal.PENCIL)
	for k in 4:
		draw_rect(Rect2(c + Vector2(-5 + k * 3, 2 - k), Vector2(2, 1)), Pal.RED)


func _draw_map_peek() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(game.L.size)), Color(0, 0, 0, 0.4))
	_draw_map()


func _to_sheet(pts: PackedVector2Array) -> PackedVector2Array:
	var sheet := _map_sheet()
	var out := PackedVector2Array()
	for p in pts:
		out.append((p - sheet.position) / sheet.size)
	return out


## Touches while the map shows: a stroke draws on it (to plan a way up), a
## tap travels (or, only looking, BACK / outside closes it); the MAP button
## opens it. True if the touch was the map's.
func _map_input(e: InputEvent) -> bool:
	if not _map_shown():
		if e is InputEventScreenTouch and e.pressed and game.expanded < 0 and map_button().size.x > 0 and map_button().grow(2).has_point(e.position):
			game.map_peek = true
			get_viewport().set_input_as_handled()
			return true
		return false
	if e is InputEventScreenTouch:
		if e.pressed:
			_pen_id = e.index
			_pen = PackedVector2Array([e.position])
			_pen_moved = false
		elif e.index == _pen_id:
			_pen_id = -1
			if _pen_moved and _pen.size() > 1:
				game.map_lines.append(_to_sheet(_pen))
			else:
				_tap_map(e.position)
			_pen = PackedVector2Array()
			_pen_moved = false
	elif e is InputEventScreenDrag and e.index == _pen_id:
		if e.position.distance_to(_pen[0]) > 4.0:
			_pen_moved = true
		if _pen_moved and e.position.distance_to(_pen[_pen.size() - 1]) >= 1.5:
			_pen.append(e.position)
	get_viewport().set_input_as_handled()
	return true


# ── An event stop ──────────────────────────────────────────────────────────────

func event_rects() -> Dictionary:
	var sheet := _map_sheet()
	var out := {"sheet": sheet, "choices": []}
	var n: int = Data.EVENTS[game.event].choices.size() if game.event != "" else 0
	var w := minf(160.0, sheet.size.x - 24.0)
	for k in n:
		out.choices.append(Rect2(roundf(sheet.get_center().x - w * 0.5), sheet.position.y + 70 + k * 22, w, 18))
	return out


func _draw_event() -> void:
	var r := event_rects()
	_paper(r.sheet)
	var ev: Dictionary = Data.EVENTS[game.event]
	_text(r.sheet.position + Vector2(6, 6), "ON THE WAY", Pal.INK)
	var hp_text := "%d/%d" % [game.hp, game.max_hp]
	_text(Vector2(r.sheet.end.x - 6 - Pal.width(hp_text) - 30, r.sheet.position.y + 6), hp_text, Pal.RED)
	_coin(Vector2(r.sheet.end.x - 26, r.sheet.position.y + 7), game.gold)
	draw_rect(Rect2(r.sheet.position.x + 5, r.sheet.position.y + 14, r.sheet.size.x - 10, 1), Pal.INK)
	var big := 2 if Pal.width(ev.title, 2) < r.sheet.size.x - 16 else 1
	_text_mid(r.sheet.get_center().x, r.sheet.position.y + 36, ev.title, Pal.INK, big)
	for k in r.choices.size():
		var rc: Rect2 = r.choices[k]
		var ok: bool = game.can_choose(k)
		_paper(rc, Pal.PAPER if ok else Pal.PAPER_DARK)
		draw_rect(rc, Pal.INK if ok else Pal.PENCIL, false, 1.0)
		_text_mid(rc.get_center().x, rc.position.y + 6, numbers(ev.choices[k].text), Pal.INK if ok else Pal.PENCIL)


# ── Options: from the menu, or the cog in a run ────────────────────────────────

## The cog: in a fight where the layout puts it; on a sheet (map, shop,
## rest, event, equipment) at its heading's right.
func cog_button() -> Rect2:
	if game.mode in ["fight", "reward"]:
		return game.L.get("cog_btn", Rect2())
	if game.mode in ["shop", "equip"]:
		var side := _side_sheet()
		return Rect2(side.position.x + 136, side.position.y + 2, 13, 11)
	if game.mode == "map":
		var msheet := _map_sheet()
		return Rect2(msheet.position.x + 108, msheet.position.y + 2, 13, 11)
	if game.mode in ["rest", "event"]:
		var sheet := _map_sheet()
		return Rect2(sheet.end.x - 74, sheet.position.y + 2, 13, 11)
	return Rect2()


func _draw_cog() -> void:
	var r := cog_button()
	if r.size.x <= 0 or game.map_peek or game.options_open or game.expanded >= 0:
		return
	_paper(r)
	var c := r.get_center().floor()  # a cogwheel: a ring with teeth
	for v in [Vector2(-1, -4), Vector2(-1, 3), Vector2(-4, -1), Vector2(3, -1)]:
		draw_rect(Rect2(c + v, Vector2(2, 1) if v.y != -1 else Vector2(1, 2)), Pal.INK)
	for v in [Vector2(-3, -3), Vector2(2, -3), Vector2(-3, 2), Vector2(2, 2)]:
		draw_rect(Rect2(c + v, Vector2.ONE), Pal.INK)
	draw_rect(Rect2(c + Vector2(-2, -2), Vector2(4, 4)), Pal.INK)
	draw_rect(Rect2(c + Vector2(-1, -1), Vector2(2, 2)), Pal.PAPER)


func options_rects() -> Dictionary:
	var m := _mid()
	var sheet := Rect2(m.x - 70, m.y - 74, 140, 196)
	var in_run: bool = game.mode != "menu"
	return {
		"sheet": sheet,
		"rotation": Rect2(m.x - 60, m.y - 48, 120, 14),
		"auto": Rect2(m.x - 60, m.y - 28, 120, 14),
		"fixed": Rect2(m.x - 60, m.y - 8, 120, 14),
		"small": Rect2(m.x - 60, m.y + 12, 120, 14),
		"symbols": Rect2(m.x - 60, m.y + 32, 120, 14),
		"keywords": Rect2(m.x - 60, m.y + 52, 120, 14),
		"menu": Rect2(m.x - 60, m.y + 72, 120, 14) if in_run else Rect2(),
		"back": Rect2(m.x - 30, m.y + 94, 60, 14),
	}


func _draw_options() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(game.L.size)), Color(0, 0, 0, 0.45))
	if game.keywords_open:
		_draw_keywords()
		return
	var r := options_rects()
	_paper(r.sheet)
	_text_mid(r.sheet.get_center().x, r.sheet.position.y + 6, "OPTIONS", Pal.INK)
	draw_rect(Rect2(r.sheet.position.x + 6, r.sheet.position.y + 14, r.sheet.size.x - 12, 1), Pal.INK)
	var labels := {"rotation": "ROTATION: " + game.rotation.to_upper(), "auto": "AUTO CARD: " + ("ON" if game.auto_card else "OFF"),
		"fixed": "FIXED AMOUNTS: " + ("ON" if game.fixed_amounts else "OFF"), "keywords": "KEYWORDS",
		"small": "SMALL NUMBERS: " + ("ON" if game.small_numbers else "OFF"),
		"symbols": "DICE: " + game.dice_mode().to_upper(),
		"menu": "QUIT TO MENU", "back": "BACK"}
	for k in labels:
		var b: Rect2 = r[k]
		if b.size.x <= 0:
			continue
		if k == "back":
			draw_rect(b, Pal.PAPER_DARK)
		draw_rect(b, Pal.INK, false, 1.0)
		_text_mid(b.get_center().x, b.position.y + 4, labels[k], Pal.INK)


## Touches for the options: the cog opens them; open, they take every touch.
func _options_input(e: InputEvent) -> bool:
	if not game.options_open:
		if e is InputEventScreenTouch and e.pressed and not game.map_peek and game.expanded < 0 and cog_button().size.x > 0 and cog_button().grow(2).has_point(e.position):
			game.options_open = true
			get_viewport().set_input_as_handled()
			return true
		return false
	if e is InputEventScreenTouch and e.pressed and game.keywords_open:  # any tap: back to the options
		game.keywords_open = false
		get_viewport().set_input_as_handled()
		return true
	if e is InputEventScreenTouch and e.pressed:
		var r := options_rects()
		if r.keywords.has_point(e.position):
			game.keywords_open = true
		elif r.rotation.has_point(e.position):
			game.next_rotation()
		elif r.auto.has_point(e.position):
			game.toggle_auto_card()
		elif r.fixed.has_point(e.position):
			game.toggle_fixed()
		elif r.small.has_point(e.position):
			game.toggle_small()
		elif r.symbols.has_point(e.position):
			game.cycle_dice()
		elif r.menu.size.x > 0 and r.menu.has_point(e.position):
			game.options_open = false
			game.mode = "menu"
		elif r.back.has_point(e.position) or not r.sheet.has_point(e.position):
			game.options_open = false
	get_viewport().set_input_as_handled()
	return true


## Two blows: the second, waiting - a tag (a blade and how much) just under
## the enemies, bobbing; their cards pulse (will_hit).
func _draw_pending_blow() -> void:
	var num := str(game.pending_blow) + (" X%d" % game.blows_left if game.blows_left > 1 else "")
	var w := 14 + Pal.width(num, 2)
	var y: float = (stage_bottom() if game.L.get("flat", false) else game.L.tray.position.y) - 16.0
	var bob := roundf(sin(Time.get_ticks_msec() / 200.0) * 1.5)
	var b := Rect2(roundf(game.L.tray.get_center().x - w * 0.5), y + bob, w, 15)
	draw_rect(Rect2(b.position + Vector2(1, 1), b.size), Pal.SHADOW)
	draw_rect(b, Color(0.12, 0.1, 0.09))
	draw_rect(b, Pal.RED, false, 1.0)
	_big_icon(b.position + Vector2(3, 4), "attack", Pal.RED.lightened(0.35))
	_text(b.position + Vector2(12, 3), num, Pal.PAPER, 2)


# ── Tips: what a thing does, in words ──────────────────────────────────────────
# A row picked (or tapped before rolling), a charm, your health: a note
# beside it saying what it does. The next tap clears it.

## The charm token at a point (in a fight), or "".
func charm_at(p: Vector2) -> String:
	var at: Vector2 = game.L.charms
	var step: Vector2 = game.L.charms_step
	var wrap: int = game.L.charms_wrap
	var across := Vector2(step.y, step.x)
	for i in game.charms.size():
		var c: Vector2 = at + step * (i % wrap) + across * (i / wrap) + Vector2(0, shift_at(at.y))
		if c.distance_to(p) <= 6.0:
			return game.charms[i]
	return ""


## What a row on the scorecard does, in words.
func row_tip(e: Dictionary) -> Array:
	var d: Dictionary = e.def
	if game.symbol_mode and (d.effect == "symbol" or d.has("d20")):
		return _sym_tip(e)
	var out := []
	var whose := ""
	if e.get("item", "") != "":
		whose = Data.GEAR[e.item].name.to_upper()
	if e.get("overlay", "") != "":
		whose += (" + " if whose != "" else "") + Data.OVERLAYS[e.overlay].name.to_upper()
	out.append([d.name.to_upper() + ("  - " + whose if whose != "" else ""), Pal.INK])
	out.append(["NEEDS: " + Data.need_text(d.need), Pal.PENCIL])
	if game.marked_mode:  # the marks on its dice say what it does
		out.append(["SWORDS HIT FOR THEIR NUMBER", EFFECT_COLOR.damage.darkened(0.2)])
		out.append(["SHIELDS BLOCK FOR THEIR NUMBER", EFFECT_COLOR.block.darkened(0.2)])
		for md in Data.MARKED_DICE:  # each die's star
			out.append([md.name + " STAR: " + Data.STARS[md.star], md.color.darkened(0.35)])
		return out
	var how := _tip_amount(d)
	var who := ""
	if d.effect == "damage":
		who = _keyword_of(d) if _keyword_of(d) != _extras_of(d) else " TARGET" + _extras_of(d)
	out.append([how + who, EFFECT_COLOR[d.effect].darkened(0.2), false, d.effect])
	for k in d.get("also", {}):
		out.append(["+%d" % Rules.sc(int(d.also[k])) + (" TARGET" if k == "damage" else ""), EFFECT_COLOR[k].darkened(0.2), false, k])
	if d.get("always", false):
		out.append(["STAPLE", Pal.PENCIL])
	return out


## A symbol slot's tip: what it needs, what its dice add up to, what it
## does with them.
func _sym_tip(e: Dictionary) -> Array:
	var d: Dictionary = e.def
	var out := [[d.name.to_upper(), Pal.INK], ["NEEDS: " + Data.need_text(d.need), Pal.PENCIL]]
	if d.has("d20"):
		out.append(["19: %d  20: %d" % [Data.SYM_D20[19][0 if d.d20 == "hit" else 1], Data.SYM_D20[20][0 if d.d20 == "hit" else 1]], EFFECT_COLOR[d.effect].darkened(0.2), false, d.effect])
		out.append(["THEN THE D20 IS SPENT", Pal.PENCIL])
		return out
	if d.get("empty", false):
		out.append(["EMPTY: A CARD GOES HERE", Pal.PENCIL])
		return out
	if e.id == "one":
		out.append(["THEN TAP A DIE: ITS SWORDS HIT", Pal.PENCIL])
		out.append(["ITS SHIELDS BLOCK", Pal.PENCIL])
		out.append(["ITS HEART HEALS", Pal.PENCIL])
		return out
	if d.has("enchant"):
		out.append(["ENCHANT:", Pal.INK])
		for l in Data.ENCHANTS[d.enchant].lines:
			out.append([l, Pal.INK])
		out.append(["ONCE A FIGHT", Pal.PENCIL])
		return out
	out.append(["TAP ITS DICE: THEIR SYMBOLS +%d" % int(d.add), Pal.INK])
	out.append(["ORANGE: HIT  BLUE: BLOCK", Pal.PENCIL])
	out.append(["BOTH: HIT THEN BLOCK", Pal.PENCIL])
	var extra := _keyword_of(d)
	if extra != "":
		out.append([extra.strip_edges(), Pal.RED.darkened(0.25)])
	var o: Dictionary = game.sym_outcome(e)
	if not o.is_empty():
		out.append(["NOW: %d" % o.amount, EFFECT_COLOR.get(o.type, Pal.INK).darkened(0.2), false, o.type])
	return out


## How much a row does, in words: "18", "THE DICE X2 +3", "THE DICE +4".
func _tip_amount(d: Dictionary) -> String:
	var fx := Rules.fixed_amount(d)
	if fx >= 0:
		return ("%dX2" % (fx / 2)) if d.get("split", false) else str(fx)
	if d.get("split", false):
		return "THE DICE HALVED +%d X2" % int(d.add)
	var m := float(d.mult)
	var a := int(d.add)
	if m == 0.0:
		return str(a)
	var t := "THE DICE"
	if m != 1.0:
		t += " X" + (str(int(m)) if m == floorf(m) else str(m))
	if a != 0:
		t += " +%d" % a
	return t


func _draw_tip() -> void:
	if game.tip == "" and game.selected == "":
		return
	var lines := []
	var near := Rect2()
	if game.tip == "you":
		near = game.L.you
		lines.append(["HEALTH %d/%d" % [game.hp, game.max_hp], Pal.RED.darkened(0.2), false, "heal"])
		lines.append(["BLOCK %d" % game.block, BLUE.darkened(0.2), false, "block"])
		if game.poison > 0:
			lines.append(["POISON %d" % game.poison, VENOM.darkened(0.3)])
		lines.append(["GOLD %d" % game.gold, Pal.GOLD.darkened(0.35)])
		for k in game.enchants:
			lines.append(["ENCHANTED: " + Data.ENCHANTS[k].name.to_upper() + (" X%d" % game.enchants[k] if game.enchants[k] > 1 else ""), Pal.INK])
	elif game.tip.begins_with("charm:"):
		var c: String = game.tip.substr(6)
		near = Rect2(game.L.charms - Vector2(5, 5), Vector2(10, 10))
		lines.append([Data.CHARMS[c].name.to_upper(), Pal.INK])
		for l in Data.CHARMS[c].lines:
			lines.append([numbers(l), Data.CHARMS[c].color.darkened(0.45)])
	else:
		var id: String = game.tip.substr(4) if game.tip.begins_with("row:") else game.selected
		for r in rows():
			if r[0] == id:
				near = r[1]
		var e := _shown_entry(id)
		if e.is_empty():
			return
		lines = row_tip(e)
	if lines.is_empty():
		return
	var w := 0
	for l in lines:
		w = maxi(w, Pal.width(l[0]) + (7 if l.size() > 3 and l[3] != "" else 0))
	var size := Vector2(w + 8, lines.size() * 7 + 6)
	var screen := Vector2(game.L.size)
	var at := Vector2(near.position.x, near.position.y - size.y - 3)  # above it...
	if at.y < 2:
		at.y = near.end.y + 3  # ...or below
	if not game.L.upright and near.position.x < 160:  # sideways, the card's at the left: beside it
		at = Vector2(near.end.x + 4, near.position.y)
	at.x = clampf(at.x, 2, screen.x - size.x - 2)
	at.y = clampf(at.y, 2, screen.y - size.y - 2)
	var box := Rect2(at.round(), size)
	draw_rect(Rect2(box.position + Vector2(2, 2), box.size), Pal.SHADOW)
	_paper(box)
	draw_rect(box, Pal.INK, false, 1.0)
	_draw_lines(box.position + Vector2(4, 4), lines)


## OPTIONS > KEYWORDS: each name and what it means, a line each.
func _draw_keywords() -> void:
	var size := Vector2(game.L.size)
	var list: Array = Data.KEYWORDS
	var w := 0.0
	for k in list:
		w = maxf(w, Pal.width(k[1]))
	var sheet := Rect2(0, 0, minf(size.x - 6, w + 58), list.size() * 9 + 24)
	sheet.position = ((size - sheet.size) * 0.5).round()
	_paper(sheet)
	_text_mid(sheet.get_center().x, sheet.position.y + 5, "KEYWORDS", Pal.INK)
	draw_rect(Rect2(sheet.position.x + 5, sheet.position.y + 13, sheet.size.x - 10, 1), Pal.INK)
	for i in list.size():
		var y: float = sheet.position.y + 18 + i * 9
		_text(Vector2(sheet.position.x + 5, y), list[i][0], Pal.RED.darkened(0.25))
		_text(Vector2(sheet.position.x + 50, y), list[i][1], Pal.PENCIL)
