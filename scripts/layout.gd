extends RefCounted
## Where everything lies on the table, held sideways (384x216) or upright
## (216x384). Rects in screen pixels, with the view looking down at the table.
## The swap button (halfway down the right side, always there) flips the
## view between the enemies and the table (dragging anywhere but the tray
## does too). END TURN sits on the table by the cup. The scorecard stays where it is whichever way you look (sideways the
## enemies stand to the right of it: stage_x; looking up, the front row's
## feet are stage_base px down the screen). Above the table is the stage
## where the enemies stand: `stage` px tall, of
## which the bottom `strip` px always show along the top of the screen (each
## enemy's health and what it'll do next). Pull the table down and the view
## looks up from it to the whole stage; everything on the table slides down.
## Sideways: the scorecard (two columns) down the left, the tray in the
## middle with the shelf under it, your health, the charms and the cup on the
## right. Upright: your health, the charms and the cup across the top, the
## tray and shelf in the middle, the scorecard (two columns) along the
## bottom - mostly tucked away below the screen (`peek` px show: its name and
## first row), dragged up to see the rest.


## ALL IN VIEW (the VIEW setting): no looking up - the enemies stand along
## the top of the screen (stage_h px tall, across stage_x), the tray shorter
## below them. Upright, the dice line up along the tray's top (dice_top), so
## with the scorecard drawn up the first row still shows: the enemies, your
## dice and the card all at once.
static func get_layout(upright: bool, all_in_view := false) -> Dictionary:
	if all_in_view and upright:
		return {
			"upright": true, "flat": true, "size": Vector2i(216, 384), "stage": 0, "strip": 0, "stage_h": 140,
			"card": Rect2(6, 344, 204, 140), "card_cols": 2, "sheet": true, "peek": 34, "row_h": 17,
			"you": Rect2(6, 143, 64, 20), "cup": Rect2(166, 142, 42, 38), "cog_btn": Rect2(72, 143, 20, 20),
			"charms": Vector2(10, 172), "charms_step": Vector2(10, 0), "charms_wrap": 14,
			"tray": Rect2(6, 184, 204, 122), "shelf": Rect2(6, 310, 204, 28), "stage_x": Vector2(0, 216), "swap": Rect2(),
			"end": Rect2(120, 143, 44, 20), "stage_base": 0, "dice_top": true, "map_btn": Rect2(94, 143, 22, 20), "reward_area": Rect2(6, 6, 204, 134),
		}
	if all_in_view:
		return {
			"upright": false, "flat": true, "size": Vector2i(384, 216), "stage": 0, "strip": 0, "stage_h": 122,
			"card": Rect2(4, 4, 150, 208), "card_cols": 2, "row_h": 24,
			"you": Rect2(326, 125, 54, 20), "cup": Rect2(331, 178, 42, 34),
			"charms": Vector2(331, 170), "charms_step": Vector2(10, 0), "charms_wrap": 5,
			"tray": Rect2(160, 126, 162, 60), "shelf": Rect2(160, 190, 162, 22), "stage_x": Vector2(158, 382), "swap": Rect2(),
			"end": Rect2(326, 148, 54, 16), "stage_base": 0, "map_btn": Rect2(158, 3, 20, 14), "cog_btn": Rect2(158, 19, 20, 14), "reward_area": Rect2(182, 4, 196, 116),
		}
	if upright:
		return {
			"upright": true, "size": Vector2i(216, 384), "stage": 170, "strip": 30,
			"card": Rect2(6, 344, 204, 140), "card_cols": 2, "sheet": true, "peek": 34, "row_h": 17,
			"you": Rect2(6, 36, 110, 22), "cup": Rect2(166, 36, 42, 46),
			"charms": Vector2(10, 74), "charms_step": Vector2(10, 0), "charms_wrap": 14,
			"tray": Rect2(6, 90, 186, 202), "shelf": Rect2(6, 296, 186, 28), "stage_x": Vector2(0, 192), "swap": Rect2(195, 236, 19, 24),
			"end": Rect2(120, 36, 44, 22), "stage_base": 200, "map_btn": Rect2(195, 206, 19, 24), "cog_btn": Rect2(195, 180, 19, 24), "reward_area": Rect2(6, 90, 186, 148),
		}
	return {
		"upright": false, "size": Vector2i(384, 216), "stage": 142, "strip": 30,
		"card": Rect2(4, 34, 150, 178), "card_cols": 2, "row_h": 22,
		"you": Rect2(326, 34, 54, 22), "cup": Rect2(331, 160, 42, 48),
		"charms": Vector2(332, 72), "charms_step": Vector2(0, 10), "charms_wrap": 9,
		"tray": Rect2(160, 34, 162, 146), "shelf": Rect2(160, 184, 162, 26), "stage_x": Vector2(156, 358), "swap": Rect2(361, 96, 20, 24),
		"end": Rect2(326, 136, 54, 18), "stage_base": 150, "map_btn": Rect2(361, 68, 20, 22), "reward_area": Rect2(160, 34, 162, 146),
	}
