extends RefCounted
## Exact vectors and color values from the approved Quiet Shelf HTML, 16.12.2026.
const ORDER := ["geo", "hydro", "pyro", "anemo", "cryo", "flora", "electro", "lumo", "limbo", "tempo", "cosmo", "eterna", "mori", "amora", "odio"]
const STYLES := {
	"geo": {"name": "Гео", "profile": ["#855d38", "#eac096", "#d6ae88"], "cup": ["#dab396", "#bc9780", "#fff3e8", "#f4dac1", "#a47b61"]},
	"hydro": {"name": "Гидро", "profile": ["#266388", "#9edffb", "#82c8e2"], "cup": ["#a3cfe6", "#83b1cd", "#edfbff", "#d7effb", "#6898b6"]},
	"pyro": {"name": "Пиро", "profile": ["#a85254", "#fbbb9f", "#e69483"], "cup": ["#e5ada8", "#c8918d", "#fff1e9", "#f8cfbc", "#ae7871"]},
	"anemo": {"name": "Анемо", "profile": ["#396e72", "#b2e8e3", "#98d2d3"], "cup": ["#addbd7", "#89bcb9", "#effffb", "#d5f3ed", "#6c9e9d"]},
	"cryo": {"name": "Крио", "profile": ["#2d6c95", "#c0ecff", "#a2d9f1"], "cup": ["#afd3ec", "#92b6d6", "#f3fbff", "#daedfc", "#7399be"]},
	"flora": {"name": "Флора", "profile": ["#267c69", "#89e9c2", "#77cdb3"], "cup": ["#a4d8c6", "#80b9a7", "#edfff6", "#d4f4e3", "#689e8b"]},
	"electro": {"name": "Электро", "profile": ["#6852a7", "#d6c7fe", "#b4a0ed"], "cup": ["#c7b4ee", "#ab98da", "#f9f4ff", "#e8d9ff", "#9079c6"]},
	"lumo": {"name": "Люмо", "profile": ["#95661e", "#ffd996", "#ecc177"], "cup": ["#edc88c", "#cbab73", "#fff6df", "#fae5b7", "#b08a51"]},
	"limbo": {"name": "Лимбо", "profile": ["#624a94", "#c8b7e5", "#a88bc9"], "cup": ["#beacd7", "#a18dbf", "#f6efff", "#dfd1f2", "#8b73ab"]},
	"tempo": {"name": "Темпо", "profile": ["#6950a1", "#c4b8ff", "#aba1e5"], "cup": ["#c4b4e8", "#ab99d2", "#f8f2ff", "#e4d7fb", "#9078be"]},
	"cosmo": {"name": "Космо", "profile": ["#3e5a9a", "#a7c7ff", "#8cabed"], "cup": ["#abc2ed", "#8faad9", "#f0f6ff", "#d4e4ff", "#7692c4"]},
	"eterna": {"name": "Этерна", "profile": ["#914b8e", "#f6a9da", "#ef9fca"], "cup": ["#dfabd0", "#bd8bb4", "#fff0fa", "#f6d5e9", "#ac75a1"]},
	"mori": {"name": "Мори", "profile": ["#596279", "#d1d9e3", "#99a8bd"], "cup": ["#bbc8dd", "#9daac0", "#f5f8ff", "#e1e9f4", "#8796af"]},
	"amora": {"name": "Амора", "profile": ["#994774", "#ffb9d1", "#ed94b4"], "cup": ["#edb5ce", "#cf96b5", "#fff0f8", "#fadbeb", "#b27d9e"]},
	"odio": {"name": "Одио", "profile": ["#a44364", "#f19db5", "#d97999"], "cup": ["#e3a9bc", "#c18a9f", "#fff0f5", "#f2ccdc", "#a56e84"]},
}
const RUNES = preload("res://alpha2d/assets/meadows_slice/ui/tools/lab_quiet_shelf/runes.svg")
const ALTAR = preload("res://alpha2d/assets/meadows_slice/ui/tools/lab_quiet_shelf/altar.svg")
const BODY = preload("res://alpha2d/assets/meadows_slice/ui/tools/lab_quiet_shelf/flask-body.svg")
const FRONT = preload("res://alpha2d/assets/meadows_slice/ui/tools/lab_quiet_shelf/flask-front.svg")
static func rune_rect(id:String,seat:bool)->Rect2:
	var i:=ORDER.find(id.to_lower())
	if i<0:return Rect2()
	var px:=63.0 if seat else 26.0
	var stride:=px+4.0
	return Rect2(Vector2((i%5)*stride+2.,floori(i/5.0)*stride+2.+(90. if seat else 0.)),Vector2.ONE*px)
