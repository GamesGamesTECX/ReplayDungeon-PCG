extends SceneTree
func _init() -> void:
	var sel := SectionSelector.new()
	var linhas: Array = ["semente,k,tentativas,microssegundos"]
	for semente in range(1, 251):
		sel.reset(); sel.seed_with(semente)
		var ex := 22; var cz := -10
		for k in range(40):
			var cat: String = sel.choose_and_register_category()
			var s: BaseSection = _criar(cat, ex, cz, semente, k)
			var t0 := Time.get_ticks_usec()
			var res: Dictionary = s.build()
			var dt := Time.get_ticks_usec() - t0
			if cat == "atraso":
				var g: AtrasoSection = AtrasoSection.new(ex, cz, semente, k, 0, 1)
				g.exit_x = g.entry_x
				var n := 0
				for a in range(AtrasoSection.MAX_ATTEMPTS):
					n += 1
					if not g._generate_snake().is_empty():
						break
				linhas.append("%d,%d,%d,%d" % [semente, k, n, dt])
			ex = res["exit_x"]
			var m := 0
			for cd in res["cells"]:
				m = maxi(m, absi(cd["cell"].z))
			cz = -(m + 1)
		sel.queue_free() if false else null
	var f := FileAccess.open("res://testes/saida/tentativas_atraso.csv", FileAccess.WRITE)
	f.store_string("\n".join(linhas) + "\n")
	f.close()
	quit()

func _criar(cat: String, ex: int, cz: int, sem: int, k: int) -> BaseSection:
	match cat:
		"transicao":	return TransicaoSection.new(ex, cz, sem, k, 0, 1)
		"recompensa":	return RecompensaSection.new(ex, cz, sem, k, 0, 1)
		"atraso":		return AtrasoSection.new(ex, cz, sem, k, 0, 1)
		"risco":		return RiscoSection.new(ex, cz, sem, k, 0, 1)
		"rush":			return RushSection.new(ex, cz, sem, k, 0, 1)
		"escolha":		return EscolhaSection.new(ex, cz, sem, k, 0, 1)
		"bifurcacao":	return BifurcacaoSection.new(ex, cz, sem, k, 0, 1)
	return TransicaoSection.new(ex, cz, sem, k, 0, 1)
