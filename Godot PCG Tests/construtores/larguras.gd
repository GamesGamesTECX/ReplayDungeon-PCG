extends SceneTree
func _initialize() -> void:
	for cat in ["atraso", "recompensa", "risco"]:
		var hist: Dictionary = {}
		var f := SectionFactory.new()
		for semente in range(1, 2001):
			var res: Dictionary = f.build_section(cat, 22, -10, semente, 0, 0, 1)
			var lo: int = 9999
			var hi: int = -9999
			for cd in res["cells"]:
				if cd["cell"].y == 0:
					lo = mini(lo, cd["cell"].x)
					hi = maxi(hi, cd["cell"].x)
			var w: int = hi - lo + 1
			hist[w] = hist.get(w, 0) + 1
		var ks: Array = hist.keys()
		ks.sort()
		var linha: String = ""
		for k in ks:
			linha += "%d:%d " % [k, hist[k]]
		print(cat, " ", linha)
	quit()
