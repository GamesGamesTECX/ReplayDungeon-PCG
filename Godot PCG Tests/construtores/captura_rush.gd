extends RushSection

static var grupos: Array = []
func _cluster_min_pushes(rows: int, boxes: Dictionary) -> int:
	var r: int = super._cluster_min_pushes(rows, boxes)
	if r >= CLUSTER_MIN_PUSHES:
		var lista: Array = []
		for c in boxes.keys():
			lista.append("%d:%d" % [c.x, c.y])
		grupos.append("%d;%d;%s" % [rows, r, " ".join(lista)])
	return r
