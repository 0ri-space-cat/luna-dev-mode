extends RefCounted
## Durable narrative knowledge belongs to the Adventure envelope, not a local rollback.
## No Entity, profile, inventory, access or world mutation is performed here.
const MERGE := "MERGE"
const PIXEL := "PIXEL"
const LILAC_SUNRISE := "res://alpha2d/assets/rewards/wallpapers/luna-lilac-sunrise.png"

var merged := false
var pixel_seen := false
var wallpaper_selected := false
var _wallpaper_art: Texture2D


func snapshot() -> Dictionary:
	var data := {"merged": merged, "pixel_seen": pixel_seen}
	# Keep old profiles and the default (unselected) snapshot compatible.
	if wallpaper_selected: data["wallpaper_selected"] = true
	return data


func restore(data: Variant) -> bool:
	if not data is Dictionary or not data.get("merged", false) is bool or not data.get("pixel_seen", false) is bool:
		return false
	var next_merged: bool = data.get("merged", false)
	var next_pixel: bool = data.get("pixel_seen", false)
	var next_wallpaper: Variant = data.get("wallpaper_selected", false)
	if not next_wallpaper is bool or (not next_merged and (next_pixel or next_wallpaper)):
		return false
	merged = next_merged
	pixel_seen = next_pixel
	wallpaper_selected = next_wallpaper
	return true


func advance(event: String) -> bool:
	match event:
		MERGE:
			if merged:
				return false
			merged = true
			return true
		PIXEL:
			if not merged or pixel_seen:
				return false
			pixel_seen = true
			return true
	return false


# This is a reward derived from the durable, voluntary merge, not a second
# achievement trigger, and never an input to any story/physics condition.
func wallpaper_available() -> bool:
	return merged


func select_wallpaper(enabled: bool) -> bool:
	if not wallpaper_available(): return false
	wallpaper_selected = enabled
	return true


func unlocked_wallpaper() -> Texture2D:
	if not wallpaper_available(): return null
	if _wallpaper_art == null: _wallpaper_art = load(LILAC_SUNRISE) as Texture2D
	return _wallpaper_art


func selected_wallpaper() -> Texture2D:
	return unlocked_wallpaper() if wallpaper_selected else null
