extends SceneTree
func _initialize() -> void:
	var formas: Dictionary = {}
	var guard: Dictionary = {}
	var aneis: Dictionary = {}
	var variantes: Dictionary = {}
	for semente in range(1, 4001):
		var s := RiscoSection.new(22, -10, semente, 0, 0, 1)
		s.build()
		var c: Dictionary = s.composition
		formas[c["forma"]] = formas.get(c["forma"], 0) + 1
		if c["forma"] == "arena":
			guard[c["guardiao"]] = guard.get(c["guardiao"], 0) + 1
			aneis[c["anel"]] = aneis.get(c["anel"], 0) + 1
		if c["forma"] == "fogo_cruzado":
			variantes[c["variante"]] = variantes.get(c["variante"], 0) + 1
	print("formas ", formas)
	print("guardioes ", guard)
	print("aneis ", aneis)
	print("variantes ", variantes)
	quit()
