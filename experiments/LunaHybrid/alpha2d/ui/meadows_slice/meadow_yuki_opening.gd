extends Control
## Rendered from the original case at 43 percent of its physical thickness.
const START_ZOOM := 1.74
const END_CROSSFADE := 2.29
const REVEAL_SCRIPTS := 2.23
const FINISH := 2.65
const BASE_SIZE := Vector2(1280.0,720.0)
const APERTURE := Rect2(417.430, 278.561, 423.701, 212.091)
const ATLAS := [
	preload("res://alpha2d/assets/meadows_slice/ui/notebook/restored/glide-opening-0.webp"),
	preload("res://alpha2d/assets/meadows_slice/ui/notebook/restored/glide-opening-1.webp"),
	preload("res://alpha2d/assets/meadows_slice/ui/notebook/restored/glide-opening-2.webp"),
	preload("res://alpha2d/assets/meadows_slice/ui/notebook/restored/glide-opening-3.webp"),
	preload("res://alpha2d/assets/meadows_slice/ui/notebook/restored/glide-opening-4.webp"),
	preload("res://alpha2d/assets/meadows_slice/ui/notebook/restored/glide-opening-5.webp"),
	preload("res://alpha2d/assets/meadows_slice/ui/notebook/restored/glide-opening-6.webp"),
	preload("res://alpha2d/assets/meadows_slice/ui/notebook/restored/glide-opening-7.webp"),
	preload("res://alpha2d/assets/meadows_slice/ui/notebook/restored/glide-opening-8.webp"),
	preload("res://alpha2d/assets/meadows_slice/ui/notebook/restored/glide-opening-9.webp"),
	preload("res://alpha2d/assets/meadows_slice/ui/notebook/restored/glide-opening-10.webp"),
	preload("res://alpha2d/assets/meadows_slice/ui/notebook/restored/glide-opening-11.webp"),
	preload("res://alpha2d/assets/meadows_slice/ui/notebook/restored/glide-opening-12.webp"),
]
const FRAMES := [
	null,
	null,
	null,
	null,
	null,
	null,
	null,
	null,
	null,
	null,
	null,
	[0, 0, 0, 445, 261, 352.722, 713.111, 408.048, 239.531],
	[0, 448, 0, 454, 267, 349.814, 702.806, 416.702, 244.611],
	[0, 905, 0, 463, 272, 346.782, 692.062, 425.725, 249.908],
	[0, 1371, 0, 474, 278, 343.646, 680.953, 435.055, 255.385],
	[0, 0, 281, 484, 284, 340.428, 669.551, 444.632, 261.006],
	[0, 487, 281, 495, 291, 337.148, 657.929, 454.392, 266.736],
	[0, 985, 281, 506, 297, 333.827, 646.161, 464.275, 272.537],
	[0, 0, 581, 516, 303, 330.485, 634.32, 474.22, 278.375],
	[0, 519, 581, 528, 310, 327.143, 622.479, 484.165, 284.213],
	[0, 1050, 581, 538, 316, 323.822, 610.711, 494.048, 290.014],
	[0, 0, 900, 549, 322, 320.542, 599.089, 503.808, 295.744],
	[0, 552, 900, 559, 328, 317.324, 587.687, 513.385, 301.365],
	[0, 1114, 900, 569, 334, 314.188, 576.578, 522.715, 306.842],
	[0, 0, 1237, 579, 340, 311.156, 565.834, 531.738, 312.139],
	[0, 582, 1237, 589, 346, 308.248, 555.529, 540.392, 317.219],
	[0, 1174, 1237, 598, 351, 305.484, 545.737, 548.616, 322.047],
	[1, 0, 0, 606, 356, 302.885, 536.53, 556.349, 326.586],
	[1, 609, 0, 614, 360, 300.473, 527.981, 563.528, 330.8],
	[1, 1226, 0, 621, 365, 298.266, 520.165, 570.093, 334.654],
	[1, 0, 368, 628, 369, 296.287, 513.153, 575.982, 338.111],
	[1, 631, 368, 633, 372, 294.556, 507.019, 581.134, 341.135],
	[1, 0, 743, 638, 375, 293.093, 501.836, 585.487, 343.69],
	[1, 641, 743, 643, 377, 291.106, 497.677, 589.793, 345.74],
	[1, 0, 1123, 646, 378, 290.239, 494.617, 592.367, 346.432],
	[1, 649, 1123, 649, 378, 288.884, 492.726, 595.595, 346.543],
	[2, 0, 0, 650, 376, 287.88, 492.08, 596.96, 345.22],
	[2, 653, 0, 652, 375, 287.06, 492.08, 597.78, 343.58],
	[2, 0, 379, 653, 373, 286.24, 492.08, 599.42, 341.94],
	[2, 656, 379, 654, 371, 285.42, 492.08, 600.24, 340.3],
	[2, 0, 755, 656, 368, 284.6, 492.08, 601.88, 337.84],
	[2, 659, 755, 658, 365, 283.78, 492.9, 603.52, 334.56],
	[2, 0, 1126, 658, 362, 283.78, 492.9, 603.52, 332.1],
	[2, 661, 1126, 657, 358, 284.6, 492.9, 603.52, 328.82],
	[3, 0, 0, 659, 357, 284.6, 492.08, 604.34, 327.18],
	[3, 662, 0, 658, 354, 286.24, 491.26, 603.52, 324.72],
	[3, 0, 360, 655, 350, 287.88, 491.26, 601.88, 321.44],
	[3, 658, 360, 655, 348, 289.52, 489.62, 601.06, 318.98],
	[3, 0, 713, 653, 352, 291.98, 482.24, 599.42, 323.08],
	[3, 656, 713, 655, 374, 291.98, 458.46, 601.06, 342.76],
	[3, 0, 1090, 659, 396, 291.98, 433.86, 604.34, 363.26],
	[3, 662, 1090, 661, 419, 291.98, 408.44, 606.8, 384.58],
	[4, 0, 0, 665, 441, 291.98, 384.66, 610.08, 404.26],
	[4, 668, 0, 667, 462, 291.98, 360.88, 611.72, 423.94],
	[4, 0, 465, 669, 482, 291.98, 337.92, 614.18, 442.8],
	[4, 672, 465, 671, 500, 291.98, 317.42, 615.82, 459.2],
	[4, 0, 968, 673, 516, 291.98, 299.38, 617.46, 473.14],
	[4, 676, 968, 673, 529, 292.8, 282.98, 617.46, 485.44],
	[5, 0, 0, 674, 540, 292.8, 269.04, 618.28, 495.28],
	[5, 677, 0, 675, 548, 292.8, 257.56, 619.1, 502.66],
	[5, 0, 551, 676, 554, 292.8, 247.72, 619.92, 508.4],
	[5, 679, 551, 676, 560, 292.8, 239.52, 619.92, 513.32],
	[5, 0, 1114, 675, 562, 292.8, 233.78, 619.92, 515.78],
	[5, 678, 1114, 676, 563, 292.8, 229.68, 619.92, 516.6],
	[6, 0, 0, 675, 563, 293.62, 226.4, 619.1, 516.6],
	[6, 678, 0, 674, 563, 293.62, 223.94, 618.28, 516.6],
	[6, 0, 566, 674, 562, 293.62, 222.3, 618.28, 515.78],
	[6, 677, 566, 674, 560, 293.62, 222.3, 618.28, 513.32],
	[6, 0, 1131, 673, 559, 293.62, 221.48, 617.46, 512.5],
	[6, 676, 1131, 673, 558, 293.62, 221.48, 617.46, 511.68],
	[7, 0, 0, 673, 557, 293.62, 221.48, 617.46, 510.86],
	[7, 676, 0, 673, 556, 293.62, 221.48, 617.46, 510.04],
	[7, 0, 560, 673, 556, 293.62, 221.48, 617.46, 510.04],
	[7, 676, 560, 673, 556, 293.62, 221.48, 617.46, 510.04],
	[7, 0, 1119, 673, 556, 293.62, 221.48, 617.46, 510.04],
	[7, 676, 1119, 673, 556, 293.62, 221.48, 617.46, 510.04],
	[8, 0, 0, 673, 556, 293.62, 221.48, 617.46, 510.04],
	[8, 676, 0, 673, 556, 293.62, 221.48, 617.46, 510.04],
	[8, 0, 559, 673, 556, 293.62, 221.48, 617.46, 510.04],
	[8, 676, 559, 673, 556, 293.62, 221.48, 617.46, 510.04],
	[8, 0, 1118, 673, 556, 293.62, 221.48, 617.46, 510.04],
	[8, 676, 1118, 673, 556, 293.62, 221.48, 617.46, 510.04],
	[9, 0, 0, 673, 556, 293.62, 221.48, 617.46, 510.04],
	[9, 676, 0, 673, 554, 293.62, 222.3, 617.46, 508.4],
	[9, 0, 559, 671, 550, 294.44, 222.3, 615.82, 505.12],
	[9, 674, 559, 670, 544, 294.44, 223.12, 615.0, 499.38],
	[9, 0, 1112, 668, 536, 295.26, 223.94, 613.36, 492.0],
	[9, 671, 1112, 664, 526, 296.9, 224.76, 610.08, 482.98],
	[10, 0, 0, 662, 514, 297.72, 226.4, 607.62, 471.5],
	[10, 665, 0, 658, 501, 299.36, 227.22, 604.34, 460.02],
	[10, 0, 517, 657, 487, 301.0, 228.86, 602.7, 446.9],
	[10, 660, 517, 660, 473, 302.64, 229.68, 605.16, 433.78],
	[10, 0, 1007, 661, 458, 305.1, 231.32, 605.98, 419.84],
	[10, 664, 1007, 663, 443, 306.74, 232.14, 608.44, 406.72],
	[11, 0, 0, 664, 429, 309.2, 232.96, 609.26, 393.6],
	[11, 667, 0, 665, 415, 311.66, 233.78, 610.08, 380.48],
	[11, 0, 432, 666, 402, 313.3, 233.78, 611.72, 369.0],
	[11, 669, 432, 667, 391, 315.76, 234.6, 611.72, 358.34],
	[11, 0, 837, 667, 381, 318.22, 234.6, 611.72, 349.32],
	[11, 670, 837, 668, 371, 319.86, 235.42, 612.54, 340.3],
	[11, 0, 1221, 668, 364, 320.68, 236.24, 612.54, 333.74],
	[11, 671, 1221, 667, 358, 322.32, 236.24, 612.54, 328.82],
	[12, 0, 0, 668, 355, 322.32, 237.06, 612.54, 325.54],
	[12, 671, 0, 669, 355, 322.32, 237.06, 613.36, 325.54],
	[12, 0, 358, 748, 397, 322.32, 237.06, 613.36, 325.54],
]

var _frame := 0
var _time := 0.0
# Final notebook screen rect is supplied by its instrument shell.
var target_rect := Rect2()


func present(time: float) -> void:
	_time = time
	_frame = clampi(int(time * 60.0),0,FRAMES.size()-1)
	queue_redraw()


func darkness() -> float:
	return 0.62 * smoothstep(0.0,0.65,_time) + 0.38 * zoom()


func zoom() -> float:
	return smoothstep(START_ZOOM,END_CROSSFADE,_time)


func screen_rect() -> Rect2:
	var ratio := minf(size.x / BASE_SIZE.x, size.y / BASE_SIZE.y)
	var origin := (size - BASE_SIZE * ratio) * 0.5
	var start := Rect2(origin + APERTURE.position * ratio, APERTURE.size * ratio)
	var finish := target_rect if target_rect.has_area() else Rect2(origin, BASE_SIZE * ratio)
	return Rect2(start.position.lerp(finish.position,zoom()),start.size.lerp(finish.size,zoom()))


func _draw() -> void:
	if FRAMES[_frame] == null:
		return
	var info: Array = FRAMES[_frame]
	var ratio := minf(size.x / BASE_SIZE.x, size.y / BASE_SIZE.y)
	var origin := (size - BASE_SIZE * ratio) * 0.5
	var source := Rect2(info[1],info[2],info[3],info[4])
	var pose := Rect2(info[5],info[6],info[7],info[8])
	var atlas: Texture2D = ATLAS[info[0]]
	if _time < START_ZOOM:
		draw_texture_rect_region(atlas,Rect2(origin + pose.position * ratio,pose.size * ratio),source)
		return

	var q := screen_rect()
	var z := q.size / APERTURE.size
	var to_source := source.size / pose.size
	var top := Rect2(pose.position,Vector2(pose.size.x,APERTURE.position.y - pose.position.y))
	var bottom := Rect2(pose.position.x,APERTURE.end.y,pose.size.x,pose.end.y - APERTURE.end.y)
	var left := Rect2(pose.position.x,APERTURE.position.y,APERTURE.position.x - pose.position.x,APERTURE.size.y)
	var right := Rect2(APERTURE.end.x,APERTURE.position.y,pose.end.x - APERTURE.end.x,APERTURE.size.y)
	var boot_opacity := 1.0 - smoothstep(.18,.79,zoom())
	var case_opacity := 1.0 - smoothstep(.91,1.0,zoom())
	# The wallpaper replaces the boot image inside the panel. The bezel itself
	# stays opaque until it has travelled past the edges of the screen.
	for piece: Rect2 in [top,bottom,left,right,APERTURE]:
		var alpha := boot_opacity if piece == APERTURE else case_opacity
		if alpha <= 0.0:
			continue
		var crop := Rect2(source.position + (piece.position - pose.position) * to_source,piece.size * to_source)
		var dest := Rect2(q.position + (piece.position - APERTURE.position) * z,piece.size * z)
		draw_texture_rect_region(atlas,dest,crop,Color(1.0,1.0,1.0,alpha))
