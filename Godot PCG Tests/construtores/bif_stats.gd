extends SceneTree
class BifV extends BifurcacaoSection:
	var composicoes: int = 0
	func _compose() -> Array:
		composicoes += 1
		return super()

func _initialize() -> void:
	var n: int = 4000
	var ramos: Dictionary = {}
	var com_beco: int = 0
	var looks: Dictionary = {}
	var tent: Dictionary = {}
	var contingencia: int = 0
	var sinuosa2: int = 0
	var sinuosas: int = 0
	var caixa: int = 0
	var plat: int = 0
	var tipos: Dictionary = {}
	for semente in range(1, n + 1):
		var s := BifV.new(22, -10, semente, 0, 0, 1)
		s.build()
		ramos[s.branches.size()] = ramos.get(s.branches.size(), 0) + 1
		var tem_beco: bool = false
		for b in s.branches:
			if b["type"] == BifurcacaoSection.TYPE_DEAD:
				tem_beco = true
			looks[b["look"]] = looks.get(b["look"], 0) + 1
			tipos[b["type"]] = tipos.get(b["type"], 0) + 1
			if b["look"] == BifurcacaoSection.LOOK_WINDING or b["look"] == BifurcacaoSection.LOOK_WEBS:
				sinuosas += 1
				if b["lane_w"] == 2:
					sinuosa2 += 1
			if b["look"] == BifurcacaoSection.LOOK_FALLING:
				plat += 1
				if b["golem"] >= 0:
					caixa += 1
		if tem_beco:
			com_beco += 1
		tent[s.composicoes] = tent.get(s.composicoes, 0) + 1
		if s.composicoes > BifurcacaoSection.COMPOSE_ATTEMPTS:
			contingencia += 1
	print("ramos ", ramos)
	print("com beco ", com_beco)
	print("aparencias (0 sinuoso,1 teias,2 espinhos,3 girador,4 inimigo,5 plataformas) ", looks)
	print("tipos (0 seguro,1 arriscado,2 beco) ", tipos)
	print("sorteios de composicao ", tent)
	print("sinuosas ", sinuosas, " com 2 colunas ", sinuosa2)
	print("plataformas ", plat, " com caixa ", caixa)
	quit()
