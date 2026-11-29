extends Control
## Everything on the table that isn't a die, drawn as pixel art at the 384x216
## screen: your scorecard (left), the enemy's card and the token showing what
## it will do (top right), your health, block and the dice cup (bottom right).
## The menu, the finds after a fight and the end of a run are papers laid on
## the table. Taps (and mouse clicks, made into taps) go to the game.

const Pal = preload("res://scripts/pal.gd")
const Data = preload("res://scripts/data.gd")

const CARD := Rect2(6, 6, 118, 204)
const ENEMY := Rect2(300, 6, 78, 98)
const TOKEN := Vector2(339, 117)
const YOU := Rect2(300, 132, 78, 22)
const CUP := Rect2(318, 160, 42, 48)

var game


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch and e.pressed:
		tap(e.position)
		get_viewport().set_input_as_handled()


## The card's rows: [box id, rect].
func rows() -> Array:
	var out := []
	var n: int = game.card.size()
	var h := minf(20.0, floorf((CARD.size.y - 18.0) / maxf(1.0, n)))
	for i in n:
		out.append([game.card[i].id, Rect2(CARD.position.x + 3, CARD.position.y + 16 + i * h, CARD.size.x - 6, h)])
	return out


## The finds on offer: [find, rect], three slips across the tray.
func slips() -> Array:
	var out := []
	for i in game.finds.size():
		out.append([game.finds[i], Rect2(134 + i * 54, 40, 50, 96)])
	return out


func menu_buttons() -> Dictionary:
	return {"start": Rect2(152, 112, 80, 18), "update": Rect2(142, 160, 100, 14)}


func tap(p: Vector2) -> void:
	match game.mode:
		"menu":
			var mb := menu_buttons()
			if mb.start.has_point(p):
				game.new_run()
			elif mb.update.has_point(p):
				game.update_tap()
		"over":
			game.mode = "menu"
		"reward":
			for s in slips():
				if s[1].has_point(p):
					game.take(s[0])
		"fight":
			for r in rows():
				if r[1].has_point(p):
					game.tap_box(r[0])
					return
			var d = game.table.die_at(p)
			if d != null:
				game.toggle_keep(d)
			elif CUP.grow(4).has_point(p) or game.table.TRAY.has_point(p):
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
	if game.mode == "menu":
		_draw_menu()
		return
	_draw_card()
	_draw_enemy()
	_draw_you()
	if game.mode == "reward":
		_draw_finds()
	elif game.mode == "over":
		_paper(Rect2(140, 70, 144, 60))
		_text_mid(212, 84, "THE RUN IS WON" if game.won else "YOU FELL", Pal.INK, 2)
		_text_mid(212, 108, "FIGHT %d OF %d" % [game.fight_i + 1, Data.RUN.size()], Pal.PENCIL)
		_text_mid(212, 118, "TAP", Pal.PENCIL)
	for p in game.popups:
		var a: float = clampf(p[3] / 0.3, 0.0, 1.0)
		_text_mid(p[0].x, p[0].y - (0.8 - p[3]) * 14.0, p[1], Color(p[2], a), 2)


func _draw_card() -> void:
	_paper(CARD)
	_text_mid(CARD.get_center().x, CARD.position.y + 5, "SCORECARD", Pal.INK)
	draw_rect(Rect2(CARD.position.x + 3, CARD.position.y + 13, CARD.size.x - 6, 1), Pal.INK)
	var rolled: bool = game.rolled and game.table.state == "idle"
	for r in rows():
		var e: Dictionary = game._entry(r[0])
		var rc: Rect2 = r[1]
		var y := rc.position.y
		var name_col := Pal.INK if not e.used else Pal.PENCIL
		_text(Vector2(rc.position.x + 2, y + 3), e.def.name, name_col)
		_text(Vector2(rc.position.x + 2, y + 10), Data.NEED_TEXT[e.def.need], Pal.PENCIL)
		draw_rect(Rect2(rc.position.x, rc.end.y - 1, rc.size.x, 1), Pal.RULE)
		var right := Vector2(rc.end.x - 3, y + 3)
		if e.used:  # crossed out, what it did written in
			draw_rect(Rect2(rc.position.x + 1, y + 5, Pal.width(e.def.name) + 2, 1), Pal.INK)
			_text_right(right, str(e.wrote) if e.wrote > 0 else "X", Pal.PENCIL)
		elif rolled:
			var n: int = game.preview(e)
			_text_right(right, str(n) if n >= 0 else "-", Pal.RED if n >= 0 else Pal.PENCIL)
		_effect_icon(Vector2(rc.end.x - 10, y + 10), e.def.effect, Pal.PENCIL)
		if game.selected == r[0]:  # ringed in pencil
			draw_rect(rc.grow(-1), Pal.RED, false, 1.0)


## A tiny sign of what a box does: a blade, a shield, a cross.
func _effect_icon(at: Vector2, effect: String, col: Color) -> void:
	match effect:
		"damage":
			for k in 5:
				draw_rect(Rect2(at + Vector2(k, 4 - k), Vector2.ONE), col)
		"block":
			draw_rect(Rect2(at + Vector2(0, 0), Vector2(5, 3)), col)
			draw_rect(Rect2(at + Vector2(1, 3), Vector2(3, 1)), col)
			draw_rect(Rect2(at + Vector2(2, 4), Vector2(1, 1)), col)
		"heal":
			draw_rect(Rect2(at + Vector2(2, 0), Vector2(1, 5)), col)
			draw_rect(Rect2(at + Vector2(0, 2), Vector2(5, 1)), col)


func _draw_enemy() -> void:
	var off := Vector2(roundf(sin(game.shake.enemy * 60.0) * 2.0), 0) if game.shake.enemy > 0.0 else Vector2.ZERO
	var r := Rect2(ENEMY.position + off, ENEMY.size)
	_paper(r)
	var pic := Rect2(r.position + Vector2(5, 5), Vector2(68, 52))
	draw_rect(pic, Color(0.18, 0.15, 0.14))
	_portrait(pic, game.enemy.kind)
	_text_mid(r.get_center().x, r.position.y + 61, game.enemy.def.name, Pal.INK)
	# health: a bar and the number
	var frac: float = clampf(float(game.enemy.hp) / float(game.enemy.def.hp), 0.0, 1.0)
	draw_rect(Rect2(r.position + Vector2(6, 70), Vector2(66, 4)), Pal.PAPER_DARK)
	draw_rect(Rect2(r.position + Vector2(6, 70), Vector2(roundf(66 * frac), 4)), Pal.RED)
	_text_mid(r.get_center().x, r.position.y + 77, "%d/%d" % [maxi(0, game.enemy.hp), game.enemy.def.hp], Pal.INK)
	if game.enemy.block > 0:
		_shield(r.position + Vector2(5, 85), game.enemy.block)
	if game.enemy.grow > 0:
		_text_right(r.position + Vector2(73, 87), "+%d" % game.enemy.grow, Pal.RED)
	# the token: what it will do next
	if game.mode == "fight":
		var m: Array = game.intent()
		draw_circle(TOKEN + Vector2(1, 1), 10.0, Pal.SHADOW)
		draw_circle(TOKEN, 10.0, Color(0.55, 0.42, 0.25))
		draw_circle(TOKEN, 8.0, Color(0.68, 0.53, 0.32))
		var n: int = m[1] + (game.enemy.grow if m[0] == "attack" else 0)
		match m[0]:
			"attack":
				for k in 6:
					draw_rect(Rect2(TOKEN + Vector2(-6 + k, 1 - k), Vector2(1, 1)), Pal.INK)
			"block":
				draw_rect(Rect2(TOKEN + Vector2(-7, -4), Vector2(5, 4)), Pal.INK)
				draw_rect(Rect2(TOKEN + Vector2(-6, 0), Vector2(3, 2)), Pal.INK)
			"grow":
				draw_rect(Rect2(TOKEN + Vector2(-6, -5), Vector2(1, 5)), Pal.INK)
				draw_rect(Rect2(TOKEN + Vector2(-8, -3), Vector2(5, 1)), Pal.INK)
		_text(TOKEN + Vector2(0, -2), str(n), Pal.INK)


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
			draw_circle(c + Vector2(0, 18), 18.0, Color(0.42, 0.44, 0.5))
			draw_rect(Rect2(c + Vector2(-11, -18), Vector2(22, 26)), Color(0.6, 0.62, 0.68))
			draw_rect(Rect2(c + Vector2(-9, -6), Vector2(18, 2)), Color(0.08, 0.08, 0.1))
			draw_rect(Rect2(c + Vector2(-1, -18), Vector2(2, 26)), Color(0.48, 0.5, 0.56))
			draw_rect(Rect2(c + Vector2(-2, -22), Vector2(4, 4)), Pal.RED)
		"ogre":
			draw_circle(c + Vector2(0, 6), 20.0, Color(0.42, 0.52, 0.3))
			draw_rect(Rect2(c + Vector2(-9, -2), Vector2(4, 3)), Color(0.9, 0.8, 0.3))
			draw_rect(Rect2(c + Vector2(5, -2), Vector2(4, 3)), Color(0.9, 0.8, 0.3))
			draw_rect(Rect2(c + Vector2(-8, 12), Vector2(16, 3)), Color(0.18, 0.12, 0.1))
			draw_rect(Rect2(c + Vector2(-8, 8), Vector2(2, 4)), Pal.BONE)
			draw_rect(Rect2(c + Vector2(6, 8), Vector2(2, 4)), Pal.BONE)


func _shield(at: Vector2, n: int) -> void:
	draw_rect(Rect2(at, Vector2(9, 7)), Color(0.45, 0.55, 0.65))
	draw_rect(Rect2(at + Vector2(2, 7), Vector2(5, 2)), Color(0.45, 0.55, 0.65))
	_text(at + Vector2(12, 2), str(n), Pal.INK)


func _draw_you() -> void:
	var off := Vector2(roundf(sin(game.shake.you * 60.0) * 2.0), 0) if game.shake.you > 0.0 else Vector2.ZERO
	var r := Rect2(YOU.position + off, YOU.size)
	_paper(r)
	# a heart and your health
	var h := r.position + Vector2(5, 7)
	for v in [Vector2(0, 1), Vector2(1, 0), Vector2(2, 1), Vector2(3, 0), Vector2(4, 1)]:
		draw_rect(Rect2(h + v, Vector2(1, 1)), Pal.RED)
	draw_rect(Rect2(h + Vector2(0, 1), Vector2(5, 2)), Pal.RED)
	draw_rect(Rect2(h + Vector2(1, 3), Vector2(3, 1)), Pal.RED)
	draw_rect(Rect2(h + Vector2(2, 4), Vector2(1, 1)), Pal.RED)
	_text(r.position + Vector2(13, 8), "%d/%d" % [game.hp, game.max_hp], Pal.INK)
	if game.block > 0:
		_shield(r.position + Vector2(48, 6), game.block)
	# the cup, with a notch for each roll left
	var can: bool = game.can_roll()
	var leather := Color(0.36, 0.22, 0.14) if can else Color(0.24, 0.16, 0.11)
	draw_rect(Rect2(CUP.position + Vector2(3, 4), CUP.size - Vector2(4, 2)), Pal.SHADOW)
	draw_colored_polygon(PackedVector2Array([CUP.position + Vector2(4, 0), CUP.position + Vector2(CUP.size.x - 4, 0),
		CUP.end - Vector2(0, 0), Vector2(CUP.position.x, CUP.end.y)]), leather)
	draw_rect(Rect2(CUP.position + Vector2(4, 0), Vector2(CUP.size.x - 8, 3)), leather.darkened(0.4))
	for band in [8, CUP.size.y - 9]:
		for x in range(int(CUP.position.x + 3), int(CUP.end.x - 3), 3):
			draw_rect(Rect2(Vector2(x, CUP.position.y + band), Vector2(2, 1)), Color(0.86, 0.7, 0.42))
	var rolls: int = Data.PLAYER.rolls + game.count_of("rolls")
	for i in rolls:
		var lit: bool = i < game.rolls_left
		draw_circle(Vector2(CUP.get_center().x + (i - (rolls - 1) * 0.5) * 9.0, CUP.get_center().y + 2), 3.0,
			Pal.BONE if lit else leather.darkened(0.3))


func _draw_finds() -> void:
	for s in slips():
		var r: Rect2 = s[1]
		_paper(r)
		var f: String = s[0]
		var name: String = "Rest" if f == "rest" else Data.GEAR[f].name
		_text_mid(r.get_center().x, r.position.y + 5, name.to_upper(), Pal.INK)
		draw_rect(Rect2(r.position.x + 4, r.position.y + 13, r.size.x - 8, 1), Pal.INK)
		var y := r.position.y + 18
		if f == "rest":
			_text_mid(r.get_center().x, y, "HEAL %d" % Data.REST_HEAL, Pal.PENCIL)
			continue
		var g: Dictionary = Data.GEAR[f]
		for id in g.boxes:
			var b: Dictionary = Data.BOXES[id]
			_text(Vector2(r.position.x + 4, y), b.name.to_upper(), Pal.INK)
			_text(Vector2(r.position.x + 4, y + 7), Data.NEED_TEXT[b.need], Pal.PENCIL)
			y += 17
		if g.has("rolls"):
			_text(Vector2(r.position.x + 4, y), "+1 ROLL", Pal.INK)
		if g.has("d6"):
			_text(Vector2(r.position.x + 4, y), "+1 DIE", Pal.INK)


func _draw_menu() -> void:
	var r := Rect2(118, 36, 148, 150)
	_paper(r)
	_text_mid(192, 52, "SCORECARD", Pal.INK, 2)
	draw_rect(Rect2(130, 66, 124, 1), Pal.INK)
	_text_mid(192, 74, "ROLL. KEEP. FILL A BOX.", Pal.PENCIL)
	_text_mid(192, 84, "SIX FIGHTS. ONE OGRE.", Pal.PENCIL)
	var mb := menu_buttons()
	draw_rect(mb.start, Pal.PAPER_DARK)
	draw_rect(mb.start, Pal.INK, false, 1.0)
	_text_mid(mb.start.get_center().x, mb.start.position.y + 6, "NEW RUN", Pal.INK)
	_text_mid(mb.update.get_center().x, mb.update.position.y + 4, game.update_label(), Pal.PENCIL)
	_text(Vector2(r.position.x + 4, r.end.y - 9), "V" + game.Update.current(), Pal.PENCIL)
