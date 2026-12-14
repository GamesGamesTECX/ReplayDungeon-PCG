extends SceneTree
const CapturaRush = preload("res://testes/construtores/captura_rush.gd")
func _init() -> void:
	var sel := SectionSelector.new()
	for semente in range(1, 1001):
		sel.reset(); sel.seed_with(semente)
		var ex := 22; var cz := -10
		for k in range(40):
			var cat: String = sel.choose_and_register_category()
			var s: BaseSection = _criar(cat, ex, cz, semente, k)
			var res: Dictionary = s.build()
			ex = res["exit_x"]
			var m := 0
			for cd in res["cells"]:
				m = maxi(m, absi(cd["cell"].z))
			cz = -(m + 1)
	var f := FileAccess.open("res://testes/saida/grupos_caixas.csv", FileAccess.WRITE)
	f.store_string("linhas;empurroes;caixas\n" + "\n".join(CapturaRush.grupos) + "\n")
	f.close()
	sel.free()
	quit()

func _criar(cat: String, ex: int, cz: int, sem: int, k: int) -> BaseSection:
	match cat:
		"transicao":	return TransicaoSection.new(ex, cz, sem, k, 0, 1)
		"recompensa":	return RecompensaSection.new(ex, cz, sem, k, 0, 1)
		"atraso":		return AtrasoSection.new(ex, cz, sem, k, 0, 1)
		"risco":		return RiscoSection.new(ex, cz, sem, k, 0, 1)
		"rush":			return CapturaRush.new(ex, cz, sem, k, 0, 1)
		"escolha":		return EscolhaSection.new(ex, cz, sem, k, 0, 1)
		"bifurcacao":	return BifurcacaoSection.new(ex, cz, sem, k, 0, 1)
	return TransicaoSection.new(ex, cz, sem, k, 0, 1)
