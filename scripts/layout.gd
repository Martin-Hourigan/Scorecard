extends RefCounted
## Where everything lies on the table, held sideways (384x216) or upright
## (216x384). Rects in screen pixels.
## Sideways: the scorecard down the left, the tray in the middle with the
## shelf under it, the enemy, its token, your health and the cup on the right.
## Upright: the enemy, its token, your health and the cup across the top, the
## tray and shelf in the middle, the scorecard (two columns) along the bottom.


static func get_layout(upright: bool) -> Dictionary:
	if upright:
		return {
			"upright": true, "size": Vector2i(216, 384),
			"card": Rect2(6, 272, 204, 106), "card_cols": 2,
			"enemy": Rect2(6, 6, 78, 98), "token": Vector2(104, 30),
			"you": Rect2(124, 6, 86, 22), "cup": Rect2(146, 40, 42, 48),
			"tray": Rect2(6, 112, 204, 124), "shelf": Rect2(6, 240, 204, 26),
		}
	return {
		"upright": false, "size": Vector2i(384, 216),
		"card": Rect2(6, 6, 118, 204), "card_cols": 1,
		"enemy": Rect2(300, 6, 78, 98), "token": Vector2(339, 117),
		"you": Rect2(300, 132, 78, 22), "cup": Rect2(318, 160, 42, 48),
		"tray": Rect2(130, 6, 164, 172), "shelf": Rect2(130, 182, 164, 28),
	}
