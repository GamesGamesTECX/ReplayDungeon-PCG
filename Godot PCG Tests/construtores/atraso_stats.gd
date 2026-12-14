extends SceneTree
class AtrasoV extends AtrasoSection:
	var tentativas: int = 0
	var reto: bool = false
	func _generate_snake() -> Array:
		tentativas += 1
		return super()
	func _straight_path() -> Array:
		reto = true
		return super()

func _initialize() -> void:
	var n: int = 4000
	var soma_razao: float = 0.0
	var soma_comp: int = 0
	var soma_prof: int = 0
	var serras: Dictionary = {}
	var tent: Dictionary = {}
	var retos: int = 0
	var alvo: Dictionary = {}
	var razoes: Array = []
	for semente in range(1, n + 1):
		var s := AtrasoV.new(22, -10, semente, 0, 0, 1)
		s.build()
		var comp: int = s.main_path.size()
		soma_comp += comp
		soma_prof += s.depth
		razoes.append(float(comp) / s.depth)
		var ns: int = 0
		for od in s.object_cells.values():
			if od["mesh"] == BaseSection.SAW:
				ns += 1
		serras[ns] = serras.get(ns, 0) + 1
		tent[s.tentativas] = tent.get(s.tentativas, 0) + 1
		if s.reto:
			retos += 1
	razoes.sort()
	print("secoes ", n)
	print("comprimento medio do caminho ", float(soma_comp) / n, " profundidade media ", float(soma_prof) / n)
	print("razao mediana ", razoes[n / 2], " min ", razoes[0], " max ", razoes[n - 1])
	print("serras ", serras)
	print("tentativas ", tent)
	print("caminho reto ", retos)
	quit()
