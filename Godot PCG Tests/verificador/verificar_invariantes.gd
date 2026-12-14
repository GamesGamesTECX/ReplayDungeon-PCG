extends SceneTree

const N_SECOES:			int = 40
const ENTRADA_INICIAL:	int = 22
const Z_INICIAL:		int = -10
const FLOOR_Y:			int = 0
const FLOOR_MESH:		int = 1

var PERMANENTES: Array = []

const RUSH_MIN_EMPURROES:	int = 2
const RUSH_MAX_EMPURROES:	int = 8
const RUSH_MAX_ESTADOS:		int = 200000

const BIF_ALCANCE_QUEDA:	int = 2
const BIF_ALCANCE_DISCO:	int = 2

const ALTA:		Array = ["risco", "rush"]
const ALIVIO:	Array = ["recompensa", "transicao"]

var DIRS4: Array = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


class TransicaoV extends TransicaoSection:
	var reparo: bool = false
	func _emergency_carve_path() -> void:
		reparo = true
		super()

class RecompensaV extends RecompensaSection:
	var reparo: bool = false
	func _emergency_carve_path() -> void:
		reparo = true
		super()

class EscolhaV extends EscolhaSection:
	var reparo: bool = false
	func _emergency_carve_path() -> void:
		reparo = true
		super()

class RiscoV extends RiscoSection:
	var reparo: bool = false
	func _emergency_carve_path() -> void:
		reparo = true
		super()

class BifurcacaoV extends BifurcacaoSection:
	var reparo: bool = false
	func _emergency_carve_path() -> void:
		reparo = true
		super()

class AtrasoV extends AtrasoSection:
	var reparo: bool = false
	var caminho_reto: bool = false
	func _emergency_carve_path() -> void:
		reparo = true
		super()
	func _straight_path() -> Array:
		caminho_reto = true
		return super()

class RushV extends RushSection:
	var reparo: bool = false
	var grupos: Array = []
	func _emergency_carve_path() -> void:
		reparo = true
		super()
	func _place_box_cluster(start_row: int, zone_len: int) -> int:
		var antes: int = _conta_caixas()
		var usadas: int = super(start_row, zone_len)
		grupos.append([start_row, usadas, _conta_caixas() - antes])
		return usadas
	func _conta_caixas() -> int:
		var n: int = 0
		for od in object_cells.values():
			if od["mesh"] == GOLEM:
				n += 1
		return n


func _criar(cat: String, ex: int, cz: int, semente: int, k: int) -> BaseSection:
	match cat:
		"transicao":	return TransicaoV.new(ex, cz, semente, k, FLOOR_Y, FLOOR_MESH)
		"recompensa":	return RecompensaV.new(ex, cz, semente, k, FLOOR_Y, FLOOR_MESH)
		"atraso":		return AtrasoV.new(ex, cz, semente, k, FLOOR_Y, FLOOR_MESH)
		"risco":		return RiscoV.new(ex, cz, semente, k, FLOOR_Y, FLOOR_MESH)
		"rush":			return RushV.new(ex, cz, semente, k, FLOOR_Y, FLOOR_MESH)
		"escolha":		return EscolhaV.new(ex, cz, semente, k, FLOOR_Y, FLOOR_MESH)
		"bifurcacao":	return BifurcacaoV.new(ex, cz, semente, k, FLOOR_Y, FLOOR_MESH)
	return TransicaoV.new(ex, cz, semente, k, FLOOR_Y, FLOOR_MESH)


func _initialize() -> void:
	PERMANENTES = BaseSection.RANGED_TRAPS + [BaseSection.BAT_ON_SPOT, BaseSection.SPINNER_DOUBLE,
		BaseSection.FIRE_CIRCLE, BaseSection.BAT_CIRCLE]

	var n_sementes: int = 1000
	var saida: String = "res://testes/saida/invariantes_por_secao.csv"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sementes="):
			n_sementes = arg.get_slice("=", 1).to_int()
		elif arg.begins_with("--saida="):
			saida = arg.get_slice("=", 1)

	if not _autoteste():
		print("AUTOTESTE FALHOU: o lote nao foi rodado")
		quit(1)
		return

	var t0: int = Time.get_ticks_msec()
	var linhas: Array = []
	var hashes: Dictionary = {}
	var regras_falhas: int = 0
	var sel: SectionSelector = SectionSelector.new()

	for semente in range(1, n_sementes + 1):
		var partida: Array = _gerar_partida(sel, semente, true)
		var hs: Array = []
		for k in range(partida.size()):
			var p: Dictionary = partida[k]
			var s = p["sec"]
			var lin: Dictionary = {
				"semente": semente, "secao": k + 1, "categoria": p["cat"],
				"i1_jogo": _ok(s.verify_path_connectivity()),
				"i1": _ok(_bfs(s, false)),
				"i2": _ok(_bfs(s, true)),
				"i3": _ok(_i3(s)),
				"i4": "", "i5": "", "i6": "", "i7": _ok(not s.reparo), "obs": []
			}
			if _bau_no_caminho(s):
				lin["obs"].append("bau no caminho principal")
			if k == 0:
				lin["obs"].append("entrada em x=%d" % s.entry_x)
			if k + 1 < partida.size():
				lin["i4"] = _ok(_i4(s, partida[k + 1]["sec"], lin["obs"]))
			match p["cat"]:
				"atraso":		lin["i5"] = _ok(_i5_atraso(s, lin["obs"]))
				"rush":			lin["i5"] = _ok(_i5_rush(s, lin["obs"]))
				"bifurcacao":	lin["i5"] = _ok(_i5_bifurcacao(s, lin["obs"]))
				"escolha":		lin["i5"] = _ok(_i5_escolha(s, lin["obs"]))
				"risco":		lin["i5"] = _ok(_i5_risco(s, lin["obs"]))
			linhas.append(lin)
			hs.append(_hash_secao(p["res"]))
		hashes[semente] = hs
		if not _regras_do_seletor_ok(partida):
			regras_falhas += 1
		if semente % 100 == 0:
			print("passada 1: %d sementes (%.0f s)" % [semente, (Time.get_ticks_msec() - t0) / 1000.0])

	randomize()
	var fabrica: SectionFactory = SectionFactory.new()
	var i6_falhas_semente: int = 0
	for semente in range(n_sementes, 0, -1):
		randi()
		var partida2: Array = _gerar_partida_original(sel, fabrica, semente)
		var igual_semente: bool = true
		for k in range(partida2.size()):
			var igual: bool = _hash_secao(partida2[k]["res"]) == hashes[semente][k] \
				and partida2[k]["cat"] == linhas[(semente - 1) * N_SECOES + k]["categoria"]
			linhas[(semente - 1) * N_SECOES + k]["i6"] = _ok(igual)
			igual_semente = igual_semente and igual
		if not igual_semente:
			i6_falhas_semente += 1
	sel.free()

	_escrever_csv(saida, linhas)
	_resumo(linhas, n_sementes, regras_falhas, i6_falhas_semente, Time.get_ticks_msec() - t0, saida)
	quit()


func _gerar_partida(sel: SectionSelector, semente: int, _anotar: bool) -> Array:
	sel.reset()
	sel.seed_with(semente)
	var ex: int = ENTRADA_INICIAL
	var cz: int = Z_INICIAL
	var partida: Array = []
	for k in range(N_SECOES):
		var cat: String = sel.choose_and_register_category()
		var s: BaseSection = _criar(cat, ex, cz, semente, k)
		var res: Dictionary = s.build()
		partida.append({"cat": cat, "sec": s, "res": res})
		ex = res["exit_x"]
		cz = -(_max_abs_z(res) + 1)
	return partida


func _gerar_partida_original(sel: SectionSelector, fabrica: SectionFactory, semente: int) -> Array:
	sel.reset()
	sel.seed_with(semente)
	var ex: int = ENTRADA_INICIAL
	var cz: int = Z_INICIAL
	var partida: Array = []
	for k in range(N_SECOES):
		var cat: String = sel.choose_and_register_category()
		var res: Dictionary = fabrica.build_section(cat, ex, cz, semente, k, FLOOR_Y, FLOOR_MESH)
		partida.append({"cat": cat, "res": res})
		ex = res["exit_x"]
		cz = -(_max_abs_z(res) + 1)
	return partida


func _max_abs_z(res: Dictionary) -> int:
	var m: int = 0
	for cd in res["cells"]:
		m = maxi(m, absi(cd["cell"].z))
	return m


func _bfs(s: BaseSection, sem_permanentes: bool) -> bool:
	var ini: Vector2i = Vector2i(s.entry_x, s.chunk_start_z)
	var fim: Vector2i = Vector2i(s.exit_x, s.chunk_start_z - s.depth + 1)
	if not _andavel(s, ini, sem_permanentes) or not _andavel(s, fim, sem_permanentes):
		return false
	var visto: Dictionary = {ini: true}
	var fila: Array = [ini]
	var i: int = 0
	while i < fila.size():
		var c: Vector2i = fila[i]
		i += 1
		if c == fim:
			return true
		for d in DIRS4:
			var n: Vector2i = c + d
			if not visto.has(n) and _andavel(s, n, sem_permanentes):
				visto[n] = true
				fila.append(n)
	return false


func _andavel(s: BaseSection, c: Vector2i, sem_permanentes: bool) -> bool:
	var fk: String = s._key(Vector3i(c.x, s.floor_y, c.y))
	if not s.floor_cells.has(fk):
		return false
	if s.floor_cells[fk]["mesh"] == BaseSection.CHEST:
		return false
	if sem_permanentes and _objeto(s, c) in PERMANENTES:
		return false
	return true


func _objeto(s: BaseSection, c: Vector2i) -> int:
	var ok: String = s._key(Vector3i(c.x, s.floor_y + 1, c.y))
	if s.object_cells.has(ok):
		return s.object_cells[ok]["mesh"]
	return -1


func _chao(s: BaseSection, c: Vector2i) -> int:
	var fk: String = s._key(Vector3i(c.x, s.floor_y, c.y))
	if s.floor_cells.has(fk):
		return s.floor_cells[fk]["mesh"]
	return -1


func _i3(s: BaseSection) -> bool:
	for cell in s.main_path.values():
		if _objeto(s, Vector2i(cell.x, cell.z)) in PERMANENTES:
			return false
	return true


func _bau_no_caminho(s: BaseSection) -> bool:
	for cell in s.main_path.values():
		if _chao(s, Vector2i(cell.x, cell.z)) == BaseSection.CHEST:
			return true
	return false


func _i4(a: BaseSection, b: BaseSection, obs: Array) -> bool:
	var saida: Vector2i = Vector2i(a.exit_x, a.chunk_start_z - a.depth + 1)
	var entrada: Vector2i = Vector2i(b.entry_x, b.chunk_start_z)
	var ok: bool = true
	if entrada.x != saida.x or entrada.y != saida.y - 1:
		obs.append("juncao desalinhada: saida %s, entrada seguinte %s" % [saida, entrada])
		ok = false
	for c in [saida]:
		if _chao(a, c) != FLOOR_MESH or _objeto(a, c) != -1:
			obs.append("saida sem chao livre")
			ok = false
	if _chao(b, entrada) != FLOOR_MESH or _objeto(b, entrada) != -1:
		obs.append("entrada seguinte sem chao livre")
		ok = false
	for cd in b.floor_cells.values():
		if cd["cell"].z > b.chunk_start_z:
			obs.append("secao seguinte invade esta")
			ok = false
			break
	return ok


func _i5_atraso(s, obs: Array) -> bool:
	var ok: bool = true
	if s.caminho_reto:
		obs.append("atraso: caminho reto (contingencia)")
	var m: Dictionary = {}
	for cell in s.main_path.values():
		m[Vector2i(cell.x, cell.z)] = true
	var pares: int = 0
	var grau_max: int = 0
	for c in m.keys():
		var g: int = 0
		for d in DIRS4:
			if m.has(c + d):
				g += 1
		pares += g
		grau_max = maxi(grau_max, g)
	pares /= 2
	if pares != m.size() - 1 or grau_max > 2 or _componentes(m) != 1:
		obs.append("atraso: caminho nao induzido (%d celulas, %d pares)" % [m.size(), pares])
		ok = false
	var trilhos: Array = []
	for od in s.object_cells.values():
		if od["mesh"] != BaseSection.SAW:
			continue
		var centro: Vector2i = Vector2i(od["cell"].x, od["cell"].z)
		var passo: Vector2i = Vector2i(1, 0) if od["orientation"] == BaseSection.ORIENT_RIGHT else Vector2i(0, 1)
		var trilho: Array = []
		for d in range(-2, 3):
			trilho.append(centro + passo * d)
		for t in trilho:
			if _chao(s, t) == -1:
				obs.append("atraso: trilho sem chao")
				ok = false
			if t != centro and m.has(t):
				obs.append("atraso: trilho cruza o caminho fora do centro")
				ok = false
		if not m.has(centro):
			obs.append("atraso: serra fora do caminho")
			ok = false
		trilhos.append(trilho)
	for i in range(trilhos.size()):
		for j in range(i + 1, trilhos.size()):
			for t in trilhos[i]:
				if t in trilhos[j]:
					obs.append("atraso: trilhos se cruzam")
					ok = false
	obs.append("atraso: %d serras" % trilhos.size())
	return ok


func _componentes(celulas: Dictionary) -> int:
	var visto: Dictionary = {}
	var n: int = 0
	for c0 in celulas.keys():
		if visto.has(c0):
			continue
		n += 1
		var fila: Array = [c0]
		visto[c0] = true
		var i: int = 0
		while i < fila.size():
			var c: Vector2i = fila[i]
			i += 1
			for d in DIRS4:
				var v: Vector2i = c + d
				if celulas.has(v) and not visto.has(v):
					visto[v] = true
					fila.append(v)
	return n


func _i5_rush(s, obs: Array) -> bool:
	var ok: bool = true
	var n_grupos: int = 0
	for g in s.grupos:
		var linha0: int = g[0]
		var usadas: int = g[1]
		var colocadas: int = g[2]
		if colocadas == 0:
			continue
		n_grupos += 1
		if usadas == 1 and colocadas == 3:
			obs.append("rush: fileira de 3 caixas (contingencia)")
		var z_de: Callable = func(r: int) -> int: return s.chunk_start_z - (RushSection.BUFFER_STEPS + r)
		var z_antes: int = z_de.call(linha0 - 1)
		var z_depois: int = z_de.call(linha0 + usadas)
		var caixas: Dictionary = {}
		for od in s.object_cells.values():
			var z: int = od["cell"].z
			if od["mesh"] == BaseSection.GOLEM and z <= z_antes and z >= z_depois:
				caixas[Vector2i(od["cell"].x, z)] = true
		var inicio: Vector2i = Vector2i(s.entry_x, z_antes)
		for cell in s.main_path.values():
			if cell.z == z_antes:
				inicio = Vector2i(cell.x, cell.z)
		var e: int = _min_empurroes(s, inicio, caixas, z_antes, z_depois)
		var locais: Dictionary = {}
		for c in caixas.keys():
			locais[Vector2i(c.x - s.entry_x, (s.chunk_start_z - c.y) - RushSection.BUFFER_STEPS - linha0)] = true
		var e_construtor: int = s._cluster_min_pushes(usadas, locais)
		obs.append("rush: grupo com %d caixas, %s empurroes (construtor: %d)" % [caixas.size(), str(e) if e >= 0 else "sem solucao", e_construtor])
		if e != e_construtor:
			obs.append("rush: resolvedores discordam")
		if e < RUSH_MIN_EMPURROES or e > RUSH_MAX_EMPURROES:
			ok = false
	if n_grupos == 0:
		return true
	return ok


func _min_empurroes(s: BaseSection, inicio: Vector2i, caixas0: Dictionary, z_antes: int, z_depois: int) -> int:
	var dentro: Callable = func(c: Vector2i) -> bool: return c.y <= z_antes and c.y >= z_depois
	var vistos: Dictionary = {}
	var fronteira: Array = [[inicio, caixas0]]
	vistos[_chave_estado(inicio, caixas0)] = true
	for empurroes in range(RUSH_MAX_EMPURROES + 1):
		var fecho: Array = []
		var i: int = 0
		var fila: Array = fronteira.duplicate()
		while i < fila.size():
			var est: Array = fila[i]
			i += 1
			fecho.append(est)
			var p: Vector2i = est[0]
			var cx: Dictionary = est[1]
			if p.y == z_depois:
				return empurroes
			for d in DIRS4:
				var n: Vector2i = p + d
				if not dentro.call(n) or cx.has(n) or not _andavel(s, n, false):
					continue
				var k: String = _chave_estado(n, cx)
				if not vistos.has(k):
					vistos[k] = true
					fila.append([n, cx])
		if vistos.size() > RUSH_MAX_ESTADOS:
			return -1
		var proxima: Array = []
		for est in fecho:
			var p: Vector2i = est[0]
			var cx: Dictionary = est[1]
			for d in DIRS4:
				var caixa: Vector2i = p + d
				if not cx.has(caixa):
					continue
				var destino: Vector2i = caixa + d
				if not dentro.call(destino) or cx.has(destino):
					continue
				var novo: Dictionary = cx.duplicate()
				novo.erase(caixa)
				if _chao(s, destino) != -1:
					novo[destino] = true
				var k: String = _chave_estado(caixa, novo)
				if not vistos.has(k):
					vistos[k] = true
					proxima.append([caixa, novo])
		if proxima.is_empty():
			return -1
		fronteira = proxima
	return 99


func _chave_estado(p: Vector2i, caixas: Dictionary) -> String:
	var partes: Array = []
	for c in caixas.keys():
		partes.append("%d,%d" % [c.x, c.y])
	partes.sort()
	return "%d,%d|%s" % [p.x, p.y, ";".join(partes)]


func _i5_bifurcacao(s: BifurcacaoSection, obs: Array) -> bool:
	var ok: bool = true
	var meio: Dictionary = {}
	for cd in s.floor_cells.values():
		var r: int = s.chunk_start_z - cd["cell"].z
		if r > s.fork_row and r < s.merge_row:
			meio[Vector2i(cd["cell"].x - s.entry_x, r)] = cd["mesh"]
	var loc: Callable = func(c: Vector2i) -> Vector2i: return Vector2i(s.entry_x + c.x, s.chunk_start_z - c.y)

	var visto: Dictionary = {}
	var pedacos_do_ramo: Array = []
	for b in s.branches:
		pedacos_do_ramo.append([])
	for c0 in meio.keys():
		if visto.has(c0):
			continue
		var pedaco: Array = [c0]
		visto[c0] = true
		var i: int = 0
		while i < pedaco.size():
			var c: Vector2i = pedaco[i]
			i += 1
			for d in DIRS4:
				var v: Vector2i = c + d
				if meio.has(v) and not visto.has(v):
					visto[v] = true
					pedaco.append(v)
		var faixas: Dictionary = {}
		for c in pedaco:
			var f: int = -1
			for j in range(s.branches.size()):
				if c.x >= s.branches[j]["lo"] and c.x <= s.branches[j]["hi"]:
					f = j
			faixas[f] = true
		if faixas.size() != 1 or faixas.has(-1):
			obs.append("bifurcacao: chao liga faixas diferentes ou fica fora delas")
			ok = false
		else:
			pedacos_do_ramo[faixas.keys()[0]].append(pedaco)

	for j in range(s.branches.size()):
		var b: Dictionary = s.branches[j]
		var tipo: String = ["seguro", "arriscado", "beco"][b["type"]]
		if pedacos_do_ramo[j].size() != 1:
			obs.append("bifurcacao: ramo %s em %d pedacos" % [tipo, pedacos_do_ramo[j].size()])
			ok = false
			continue
		var pedaco: Array = pedacos_do_ramo[j][0]
		var liga_divisao: bool = false
		var liga_juncao: bool = false
		var ponta: int = -1
		for c in pedaco:
			if c.y == s.fork_row + 1 and _chao(s, loc.call(Vector2i(c.x, s.fork_row))) != -1:
				liga_divisao = true
			if c.y == s.merge_row - 1 and _chao(s, loc.call(Vector2i(c.x, s.merge_row))) != -1:
				liga_juncao = true
			ponta = maxi(ponta, c.y)
		if not liga_divisao:
			obs.append("bifurcacao: ramo %s nao liga a divisao" % tipo)
			ok = false
		if b["type"] != BifurcacaoSection.TYPE_DEAD and not liga_juncao:
			obs.append("bifurcacao: ramo %s nao chega na juncao" % tipo)
			ok = false
		if b["type"] == BifurcacaoSection.TYPE_DEAD:
			if liga_juncao:
				obs.append("bifurcacao: beco chega na juncao")
				ok = false
			var primeira_queda: int = 999
			var pivo: int = -1
			for c in pedaco:
				if meio[c] == BaseSection.PLATFORM_FALLING:
					primeira_queda = mini(primeira_queda, c.y)
				var o: int = _objeto(s, loc.call(c))
				if o == BaseSection.SPINNER_DOUBLE or o == BaseSection.FIRE_CIRCLE:
					pivo = c.y
			if primeira_queda != 999 and ponta - primeira_queda > BIF_ALCANCE_QUEDA:
				obs.append("bifurcacao: ponta do beco longe da primeira plataforma")
				ok = false
			if pivo >= 0 and ponta - pivo < BIF_ALCANCE_DISCO + 1:
				obs.append("bifurcacao: ponta do beco dentro do alcance do disco")
				ok = false
			var com_caixa: bool = false
			for c in pedaco:
				if _objeto(s, loc.call(c)) == BaseSection.GOLEM:
					com_caixa = true
			obs.append("bifurcacao: beco%s%s%s" % [" com plataformas" if primeira_queda != 999 else "",
				" com disco" if pivo >= 0 else "", " com caixa" if com_caixa else ""])
		else:
			for c in pedaco:
				if _objeto(s, loc.call(c)) == BaseSection.GOLEM:
					obs.append("bifurcacao: ramo viavel com caixa")
					if _chao(s, loc.call(Vector2i(c.x, s.merge_row + 1))) != -1:
						obs.append("bifurcacao: caixa do ramo viavel nao tem onde cair")
						ok = false
	return ok


func _alcance(s, ini: Vector2i, bloqueia: Callable) -> Dictionary:
	var visto: Dictionary = {}
	if not _andavel(s, ini, false) or bloqueia.call(ini):
		return visto
	visto[ini] = true
	var fila: Array = [ini]
	var i: int = 0
	while i < fila.size():
		var c: Vector2i = fila[i]
		i += 1
		for d in DIRS4:
			var n: Vector2i = c + d
			if not visto.has(n) and _andavel(s, n, false) and not bloqueia.call(n):
				visto[n] = true
				fila.append(n)
	return visto


func _entrada(s) -> Vector2i:
	return Vector2i(s.entry_x, s.chunk_start_z)


func _saida(s) -> Vector2i:
	return Vector2i(s.exit_x, s.chunk_start_z - s.depth + 1)


func _celulas_com(s, meshes: Array) -> Array:
	var r: Array = []
	for od in s.object_cells.values():
		if od["cell"].y == s.floor_y + 1 and od["mesh"] in meshes:
			r.append(Vector2i(od["cell"].x, od["cell"].z))
	return r


func _trilhos(s) -> Dictionary:
	var t: Dictionary = {}
	for od in s.object_cells.values():
		if od["mesh"] != BaseSection.SAW or od["cell"].y != s.floor_y + 1:
			continue
		var centro: Vector2i = Vector2i(od["cell"].x, od["cell"].z)
		var passo: Vector2i = Vector2i(1, 0) if od["orientation"] == BaseSection.ORIENT_RIGHT else Vector2i(0, 1)
		for d in range(-2, 3):
			t[centro + passo * d] = centro
	return t


func _i5_escolha(s, obs: Array) -> bool:
	var ok: bool = true
	var corredor: Dictionary = {}
	for cell in s.main_path.values():
		corredor[Vector2i(cell.x, cell.z)] = true
	var trilha: Dictionary = {}
	for cd in s.floor_cells.values():
		var p: Vector2i = Vector2i(cd["cell"].x, cd["cell"].z)
		if not corredor.has(p):
			trilha[p] = cd["mesh"]
	var visto: Dictionary = {}
	var n_trilhas: int = 0
	var n_baus: int = 0
	for c0 in trilha.keys():
		if visto.has(c0):
			continue
		var pedaco: Array = [c0]
		visto[c0] = true
		var i: int = 0
		while i < pedaco.size():
			var c: Vector2i = pedaco[i]
			i += 1
			for d in DIRS4:
				var v: Vector2i = c + d
				if trilha.has(v) and not visto.has(v):
					visto[v] = true
					pedaco.append(v)
		n_trilhas += 1
		var contatos: int = 0
		var ligada: Vector2i = c0
		var pares: int = 0
		var grau: Dictionary = {}
		var bau: Vector2i = Vector2i(0, 0)
		var tem_bau: bool = false
		for c in pedaco:
			var g: int = 0
			for d in DIRS4:
				if corredor.has(c + d):
					contatos += 1
					ligada = c
				if trilha.has(c + d):
					g += 1
			grau[c] = g
			pares += g
			if trilha[c] == BaseSection.CHEST:
				bau = c
				tem_bau = true
		pares /= 2
		if contatos != 1:
			obs.append("escolha: trilha encosta no corredor em %d celulas" % contatos)
			ok = false
		var grau_max: int = 0
		for c in pedaco:
			grau_max = maxi(grau_max, grau[c])
		if pares != pedaco.size() - 1 or grau_max > 2:
			obs.append("escolha: trilha com mais de 1 bloco de largura")
			ok = false
		if tem_bau:
			n_baus += 1
			if pedaco.size() > 1 and (grau[bau] != 1 or bau == ligada):
				obs.append("escolha: bau fora da ponta da trilha")
				ok = false
	obs.append("escolha: %d trilhas, %d baus" % [n_trilhas, n_baus])
	return ok


func _i5_risco(s, obs: Array) -> bool:
	var forma: String = s.composition.get("forma", "")
	obs.append("risco: " + forma)
	match forma:
		"arena":			return _risco_arena(s, obs)
		"fogo_cruzado":		return _risco_fogo_cruzado(s, obs)
		"slalom":			return _risco_slalom(s, obs)
		"teia_esqueleto":	return _risco_teia(s, obs)
	obs.append("risco: composicao desconhecida")
	return false


func _risco_arena(s, obs: Array) -> bool:
	var espinhos: Array = _celulas_com(s, [BaseSection.SPIKE])
	if espinhos.is_empty():
		obs.append("risco arena: sem anel")
		return false
	var soma: Vector2i = Vector2i(0, 0)
	for e in espinhos:
		soma += e
	var centro: Vector2i = Vector2i(soma.x / espinhos.size(), soma.y / espinhos.size())
	var sem_espinho: Callable = func(c: Vector2i) -> bool: return _objeto(s, c) == BaseSection.SPIKE
	var ok: bool = true
	if _alcance(s, _entrada(s), sem_espinho).has(_saida(s)):
		obs.append("risco arena: anel pode ser contornado")
		ok = false
	if _alcance(s, _entrada(s), sem_espinho).has(centro):
		obs.append("risco arena: entrada chega ao centro sem pisar em espinho")
		ok = false
	if _alcance(s, centro, sem_espinho).has(_saida(s)):
		obs.append("risco arena: centro chega a saida sem pisar em espinho")
		ok = false
	return ok


func _risco_fogo_cruzado(s, obs: Array) -> bool:
	var ok: bool = true
	for cd in s.floor_cells.values():
		var p: Vector2i = Vector2i(cd["cell"].x, cd["cell"].z)
		if _chao(s, p + Vector2i(1, 0)) != -1 and _chao(s, p + Vector2i(0, -1)) != -1 and _chao(s, p + Vector2i(1, -1)) != -1:
			obs.append("risco fogo cruzado: chao com mais de 1 bloco de largura")
			ok = false
			break
	var ordem: Array = _ordem_do_caminho(s)
	if ordem.is_empty():
		obs.append("risco fogo cruzado: caminho principal nao e uma linha so")
		return false
	var trilhos: Dictionary = _trilhos(s)
	var linhas_tiro: Dictionary = {}
	for a in _celulas_com(s, BaseSection.RANGED_TRAPS):
		linhas_tiro[a.y] = true
	var perigo: Dictionary = {}
	for i in range(ordem.size()):
		var c: Vector2i = ordem[i]
		if _objeto(s, c) == BaseSection.SPIKE or trilhos.has(c) or linhas_tiro.has(c.y):
			perigo[i] = true
	for i in perigo.keys():
		if i == 0 or perigo.has(i - 1):
			obs.append("risco fogo cruzado: perigo sem celula de espera antes")
			ok = false
		elif _chao(s, ordem[i - 1]) == BaseSection.PLATFORM_FALLING:
			obs.append("risco fogo cruzado: plataforma que cai na celula de espera")
			ok = false
	obs.append("risco fogo cruzado: %d perigos no caminho" % perigo.size())
	return ok


func _ordem_do_caminho(s) -> Array:
	var m: Dictionary = {}
	for cell in s.main_path.values():
		m[Vector2i(cell.x, cell.z)] = true
	var ordem: Array = []
	var atual: Vector2i = _entrada(s)
	var anterior: Vector2i = Vector2i(1 << 20, 0)
	while m.has(atual):
		ordem.append(atual)
		var proximas: Array = []
		for d in DIRS4:
			var n: Vector2i = atual + d
			if m.has(n) and n != anterior:
				proximas.append(n)
		if proximas.size() > 1 or ordem.size() > m.size():
			return []
		if proximas.is_empty():
			break
		anterior = atual
		atual = proximas[0]
	if ordem.size() != m.size() or ordem[ordem.size() - 1] != _saida(s):
		return []
	return ordem


func _risco_slalom(s, obs: Array) -> bool:
	var ok: bool = true
	var trilhos: Dictionary = _trilhos(s)
	var chao_por_linha: Dictionary = {}
	for cd in s.floor_cells.values():
		var z: int = cd["cell"].z
		chao_por_linha[z] = chao_por_linha.get(z, 0) + 1
	var linhas: Array = []
	for c in _celulas_com(s, [BaseSection.SAW]):
		if not linhas.has(c.y):
			linhas.append(c.y)
	linhas.sort()
	linhas.reverse()
	for k in range(linhas.size() - 1):
		var tem_livre: bool = false
		for z in range(linhas[k] - 1, linhas[k + 1], -1):
			if chao_por_linha.get(z, 0) >= RiscoSection.SLALOM_WIDTH and not _linha_tem_serra(s, z):
				tem_livre = true
		if not tem_livre:
			obs.append("risco slalom: trilhos sem linha livre entre eles")
			ok = false
	var bloqueio: Dictionary = {}
	for c in trilhos.keys():
		var aberta: bool = false
		for cd in s.floor_cells.values():
			var p: Vector2i = Vector2i(cd["cell"].x, cd["cell"].z)
			if p.y == c.y and not trilhos.has(p):
				aberta = true
				break
		if aberta:
			bloqueio[c] = true
	var fora_do_trilho: Callable = func(c: Vector2i) -> bool: return bloqueio.has(c)
	if not _alcance(s, _entrada(s), fora_do_trilho).has(_saida(s)):
		obs.append("risco slalom: sem rota fora dos trilhos das linhas abertas")
		ok = false
	obs.append("risco slalom: %d trilhos" % linhas.size())
	return ok


func _linha_tem_serra(s, z: int) -> bool:
	for c in _celulas_com(s, [BaseSection.SAW]):
		if c.y == z:
			return true
	return false


func _risco_teia(s, obs: Array) -> bool:
	var ok: bool = true
	var teias: Dictionary = {}
	for c in _celulas_com(s, [BaseSection.WEB]):
		teias[c] = true
	var linhas: Dictionary = {}
	for cd in s.floor_cells.values():
		var p: Vector2i = Vector2i(cd["cell"].x, cd["cell"].z)
		if not linhas.has(p.y):
			linhas[p.y] = [0, 0]
		linhas[p.y][0] += 1
		if teias.has(p):
			linhas[p.y][1] += 1
	var portoes: Dictionary = {}
	for z in linhas.keys():
		if linhas[z][0] > 0 and linhas[z][0] == linhas[z][1]:
			portoes[z] = true
	if portoes.size() != int(s.composition.get("portoes", -1)) or portoes.is_empty():
		obs.append("risco teia: %d linhas inteiras de teia para %d portoes" % [portoes.size(), int(s.composition.get("portoes", -1))])
		ok = false
	var teia_fora_do_portao: Callable = func(c: Vector2i) -> bool: return teias.has(c) and not portoes.has(c.y)
	if not _alcance(s, _entrada(s), teia_fora_do_portao).has(_saida(s)):
		obs.append("risco teia: sem rota sem teia fora dos portoes")
		ok = false
	for e in _celulas_com(s, [BaseSection.SKELETON]):
		for cell in s.main_path.values():
			if maxi(absi(e.x - cell.x), absi(e.y - cell.z)) < 2:
				obs.append("risco teia: esqueleto a menos de 2 celulas do caminho")
				ok = false
				break
	obs.append("risco teia: %d portoes" % portoes.size())
	return ok


func _hash_secao(res: Dictionary) -> String:
	var partes: PackedStringArray = PackedStringArray()
	for cd in res["cells"]:
		var c: Vector3i = cd["cell"]
		partes.append("%d,%d,%d,%d,%d" % [c.x, c.y, c.z, cd["mesh"], cd["orientation"]])
	partes.sort()
	return ";".join(partes).sha256_text()


func _regras_do_seletor_ok(partida: Array) -> bool:
	var seguidas_alta: int = 0
	var sem_alivio: int = 0
	for k in range(partida.size()):
		var cat: String = partida[k]["cat"]
		if cat in ALTA:
			if k < 2:
				return false
			seguidas_alta += 1
		else:
			seguidas_alta = 0
		sem_alivio = 0 if cat in ALIVIO else sem_alivio + 1
		if seguidas_alta > 2 or sem_alivio > 5:
			return false
	return true


func _ok(v: bool) -> String:
	return "ok" if v else "falha"


func _escrever_csv(caminho: String, linhas: Array) -> void:
	var f: FileAccess = FileAccess.open(caminho, FileAccess.WRITE)
	if f == null:
		push_error("nao consegui abrir %s" % caminho)
		return
	f.store_line("semente,secao,categoria,i1_jogo,i1,i2,i3,i4,i5,i6,i7,obs")
	for l in linhas:
		f.store_line("%d,%d,%s,%s,%s,%s,%s,%s,%s,%s,%s,\"%s\"" % [l["semente"], l["secao"], l["categoria"],
			l["i1_jogo"], l["i1"], l["i2"], l["i3"], l["i4"], l["i5"], l["i6"], l["i7"], " | ".join(l["obs"])])
	f.close()


func _resumo(linhas: Array, n_sementes: int, regras_falhas: int, i6_sementes: int, ms: int, saida: String) -> void:
	print("")
	print("=== %d sementes x %d secoes = %d secoes (%.0f s) ===" % [n_sementes, N_SECOES, linhas.size(), ms / 1000.0])
	for inv in ["i1_jogo", "i1", "i2", "i3", "i4", "i5", "i6", "i7"]:
		var n: int = 0
		var f: int = 0
		for l in linhas:
			if l[inv] == "":
				continue
			n += 1
			if l[inv] == "falha":
				f += 1
		print("%-8s verificadas %6d   falhas %5d" % [inv, n, f])
	print("I6: sementes com alguma diferenca: %d" % i6_sementes)
	print("regras do seletor: sementes com violacao: %d" % regras_falhas)
	var cats: Dictionary = {}
	for l in linhas:
		var c: String = l["categoria"]
		if not cats.has(c):
			cats[c] = {"n": 0, "i1": 0, "i2": 0, "i5": 0, "i7": 0, "bau": 0, "reto": 0, "fileira": 0}
		cats[c]["n"] += 1
		for inv in ["i1", "i2", "i5", "i7"]:
			if l[inv] == "falha":
				cats[c][inv] += 1
		var o: String = " | ".join(l["obs"])
		if o.contains("bau no caminho"):
			cats[c]["bau"] += 1
		if o.contains("caminho reto"):
			cats[c]["reto"] += 1
		if o.contains("fileira de 3"):
			cats[c]["fileira"] += 1
	print("")
	print("categoria     secoes  falhaI1 falhaI2 falhaI5 reparoI7  bau-no-caminho  cobra-reta  fileira-3")
	for c in cats.keys():
		var v: Dictionary = cats[c]
		print("%-12s %7d %8d %7d %7d %8d %15d %11d %10d" % [c, v["n"], v["i1"], v["i2"], v["i5"], v["i7"], v["bau"], v["reto"], v["fileira"]])
	print("")
	print("detalhe por secao em %s" % ProjectSettings.globalize_path(saida))


func _autoteste() -> bool:
	var casos: Array = []
	var o: Array = []

	var t = _criar("transicao", 22, -10, 7, 0)
	t.build()
	var antes1: bool = _bfs(t, false)
	_apagar_fileira(t, t.chunk_start_z - t.depth / 2)
	casos.append(["I1 acusa fileira apagada", antes1 and not _bfs(t, false)])

	t = _criar("transicao", 22, -10, 8, 0)
	t.build()
	var antes2: bool = _bfs(t, true)
	_encher_fileira(t, t.chunk_start_z - t.depth / 2, BaseSection.BAT_ON_SPOT)
	casos.append(["I2 acusa fileira de perigos permanentes", antes2 and not _bfs(t, true) and _bfs(t, false)])

	t = _criar("transicao", 22, -10, 9, 0)
	t.build()
	var antes3: bool = _i3(t)
	var c3: Vector3i = t.main_path.values()[t.main_path.size() / 2]
	t.object_cells[t._key(Vector3i(c3.x, t.floor_y + 1, c3.z))] = {"cell": Vector3i(c3.x, t.floor_y + 1, c3.z), "mesh": BaseSection.ARROW_SHOOTER, "orientation": 0}
	casos.append(["I3 acusa atirador no caminho principal", antes3 and not _i3(t)])

	var a = _criar("transicao", 22, -10, 10, 0)
	var ra: Dictionary = a.build()
	var b_certa = _criar("escolha", ra["exit_x"], -(_max_abs_z(ra) + 1), 10, 1)
	b_certa.build()
	var b_errada = _criar("escolha", ra["exit_x"] + 1, -(_max_abs_z(ra) + 1), 10, 1)
	b_errada.build()
	casos.append(["I4 acusa juncao desalinhada", _i4(a, b_certa, o) and not _i4(a, b_errada, o)])

	var at = _criar("atraso", 22, -10, 5, 0)
	at.build()
	var antes5a: bool = _i5_atraso(at, o)
	var extra: Vector3i = Vector3i(0, 0, 0)
	for cell in at.main_path.values():
		var vizinhos: Array = []
		var livres: Array = []
		for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			if at.main_path.has(at._key(cell + d)):
				vizinhos.append(cell + d)
			else:
				livres.append(cell + d)
		if vizinhos.size() == 2 and not livres.is_empty():
			extra = livres[0]
			break
	at.carve_main(extra.x, extra.z)
	casos.append(["I5 acusa caminho do atraso nao induzido", antes5a and not _i5_atraso(at, o)])

	at = _criar("atraso", 22, -10, _semente_com_serra(), 0)
	at.build()
	var antes5b: bool = _i5_atraso(at, o)
	for od in at.object_cells.values().duplicate():
		if od["mesh"] == BaseSection.SAW:
			var c: Vector3i = od["cell"] + (Vector3i(1, 0, 0) if od["orientation"] == BaseSection.ORIENT_RIGHT else Vector3i(0, 0, 1))
			at.object_cells[at._key(c)] = {"cell": c, "mesh": BaseSection.SAW, "orientation": od["orientation"]}
			break
	casos.append(["I5 acusa trilhos de serra que se cruzam", antes5b and not _i5_atraso(at, o)])

	var ru = null
	for semente in range(1, 500):
		ru = _criar("rush", 22, -10, semente, 0)
		ru.build()
		if _conta_mesh(ru, BaseSection.GOLEM) >= 4:
			break
	var antes5c: bool = _i5_rush(ru, o)
	for k in ru.object_cells.keys():
		if ru.object_cells[k]["mesh"] == BaseSection.GOLEM:
			ru.object_cells.erase(k)
	casos.append(["I5 acusa grupo de caixas que nao exige empurrao", antes5c and not _i5_rush(ru, o)])

	ru = _criar("rush", 22, -10, _semente_com_caixas(), 0)
	ru.build()
	var antes5d: bool = _i5_rush(ru, o)
	for g in ru.grupos:
		if g[2] > 0:
			var z_depois: int = ru.chunk_start_z - (RushSection.BUFFER_STEPS + g[0] + g[1])
			_apagar_fileira(ru, z_depois)
			break
	casos.append(["I5 acusa grupo de caixas sem saida", antes5d and not _i5_rush(ru, o)])

	var bf = _criar("bifurcacao", 22, -10, 3, 0)
	bf.build()
	var antes5e: bool = _i5_bifurcacao(bf, o)
	var r_meio: int = (bf.fork_row + bf.merge_row) / 2
	var col_vazia: int = bf.branches[0]["hi"] + 1
	bf.carve_floor(bf.entry_x + col_vazia, bf.chunk_start_z - r_meio)
	bf.carve_floor(bf.entry_x + col_vazia, bf.chunk_start_z - r_meio - 1)
	casos.append(["I5 acusa ligacao entre ramos", antes5e and not _i5_bifurcacao(bf, o)])

	bf = null
	for semente in range(1, 500):
		bf = _criar("bifurcacao", 22, -10, semente, 0)
		bf.build()
		var tem_beco: bool = false
		for br in bf.branches:
			if br["type"] == BifurcacaoSection.TYPE_DEAD:
				tem_beco = true
		if tem_beco:
			break
	var antes5f: bool = _i5_bifurcacao(bf, o)
	for br in bf.branches:
		if br["type"] == BifurcacaoSection.TYPE_DEAD:
			var ponta: Vector2i = br["cells"][br["cells"].size() - 1]
			for r in range(ponta.y, bf.merge_row + 1):
				bf.carve_floor(bf.entry_x + ponta.x, bf.chunk_start_z - r)
	casos.append(["I5 acusa beco que chega na juncao", antes5f and not _i5_bifurcacao(bf, o)])

	t = _criar("transicao", 22, -10, 11, 0)
	var r6: Dictionary = t.build()
	var h_antes: String = _hash_secao(r6)
	var r6b: Dictionary = r6.duplicate(true)
	r6b["cells"][0]["orientation"] = (r6b["cells"][0]["orientation"] + 10) % 24
	var es = null
	for semente in range(1, 500):
		es = _criar("escolha", 22, -10, semente, 0)
		es.build()
		if es.floor_cells.size() > es.main_path.size():
			break
	var antes5g: bool = _i5_escolha(es, o)
	for cd in es.floor_cells.values().duplicate():
		var p: Vector2i = Vector2i(cd["cell"].x, cd["cell"].z)
		if absi(p.x - es.entry_x) == 1 and not es.main_path.has(es._key(cd["cell"])):
			es.carve_floor(p.x, p.y - 1)
			break
	casos.append(["I5 acusa trilha da escolha encostada em duas celulas", antes5g and not _i5_escolha(es, o)])

	var ri = _risco_com("arena")
	var antes5h: bool = _i5_risco(ri, o)
	var esp: Array = _celulas_com(ri, [BaseSection.SPIKE])
	var topo: Vector2i = esp[0]
	for e in esp:
		if e.x == ri.entry_x and e.y > topo.y:
			topo = e
	ri.object_cells.erase(ri._key(Vector3i(topo.x, ri.floor_y + 1, topo.y)))
	casos.append(["I5 acusa anel da arena com buraco", antes5h and not _i5_risco(ri, o)])

	ri = _risco_com("fogo_cruzado")
	var antes5i: bool = _i5_risco(ri, o)
	var ordem: Array = _ordem_do_caminho(ri)
	var tiro: Dictionary = {}
	for atirador in _celulas_com(ri, BaseSection.RANGED_TRAPS):
		tiro[atirador.y] = true
	for i in range(1, ordem.size()):
		if tiro.has(ordem[i].y):
			ri.replace_floor(ordem[i - 1].x, ordem[i - 1].y, BaseSection.PLATFORM_FALLING)
			break
	casos.append(["I5 acusa plataforma na celula de espera do fogo cruzado", antes5i and not _i5_risco(ri, o)])

	ri = _risco_com("slalom")
	var antes5j: bool = _i5_risco(ri, o)
	var serra: Vector2i = _celulas_com(ri, [BaseSection.SAW])[0]
	var nova: Vector3i = Vector3i(serra.x, ri.floor_y + 1, serra.y - 1)
	ri.object_cells[ri._key(nova)] = {"cell": nova, "mesh": BaseSection.SAW, "orientation": BaseSection.ORIENT_RIGHT}
	casos.append(["I5 acusa trilhos do slalom sem linha livre", antes5j and not _i5_risco(ri, o)])

	ri = _risco_com("teia_esqueleto")
	var antes5k: bool = _i5_risco(ri, o)
	var por_linha: Dictionary = {}
	for c in _celulas_com(ri, [BaseSection.WEB]):
		por_linha[c.y] = por_linha.get(c.y, []) + [c]
	var maior: Array = []
	for z in por_linha.keys():
		if por_linha[z].size() > maior.size():
			maior = por_linha[z]
	ri.object_cells.erase(ri._key(Vector3i(maior[0].x, ri.floor_y + 1, maior[0].y)))
	casos.append(["I5 acusa portao de teia com buraco", antes5k and not _i5_risco(ri, o)])

	ri = _risco_com("teia_esqueleto")
	var antes5l: bool = _i5_risco(ri, o)
	for k in ri.object_cells.keys():
		if ri.object_cells[k]["mesh"] == BaseSection.SKELETON:
			var od: Dictionary = ri.object_cells[k]
			ri.object_cells.erase(k)
			var cam: Vector3i = ri.main_path.values()[ri.main_path.size() / 2]
			var perto: Vector3i = Vector3i(cam.x + 1, ri.floor_y + 1, cam.z)
			od["cell"] = perto
			ri.object_cells[ri._key(perto)] = od
			break
	casos.append(["I5 acusa esqueleto perto do caminho", antes5l and not _i5_risco(ri, o)])

	casos.append(["I6 acusa uma celula diferente", h_antes == _hash_secao(t.get_result()) and h_antes != _hash_secao(r6b)])

	t = _criar("transicao", 22, -10, 12, 0)
	t.build()
	var antes7: bool = not t.reparo
	_apagar_fileira(t, t.chunk_start_z - t.depth / 2)
	t.finalize()
	casos.append(["I7 anota o reparo de contingencia", antes7 and t.reparo])

	var tudo: bool = true
	print("autoteste (cada checagem precisa acusar o defeito colocado de proposito):")
	for c in casos:
		print("  %-50s %s" % [c[0], "ok" if c[1] else "FALHOU"])
		tudo = tudo and c[1]
	return tudo


func _apagar_fileira(s, z: int) -> void:
	for k in s.floor_cells.keys():
		if s.floor_cells[k]["cell"].z == z:
			s.floor_cells.erase(k)
			s.main_path.erase(k)


func _encher_fileira(s, z: int, mesh: int) -> void:
	for cd in s.floor_cells.values():
		if cd["cell"].z == z:
			var c: Vector3i = cd["cell"] + Vector3i(0, 1, 0)
			s.object_cells[s._key(c)] = {"cell": c, "mesh": mesh, "orientation": 0}


func _conta_mesh(s, mesh: int) -> int:
	var n: int = 0
	for od in s.object_cells.values():
		if od["mesh"] == mesh:
			n += 1
	return n


func _semente_com_serra() -> int:
	for semente in range(1, 500):
		var at = _criar("atraso", 22, -10, semente, 0)
		at.build()
		if _conta_mesh(at, BaseSection.SAW) >= 1:
			return semente
	return 1


func _semente_com_caixas() -> int:
	for semente in range(1, 500):
		var ru = _criar("rush", 22, -10, semente, 0)
		ru.build()
		if _conta_mesh(ru, BaseSection.GOLEM) >= 4:
			return semente
	return 1


func _risco_com(forma: String):
	for semente in range(1, 2000):
		var ri = _criar("risco", 22, -10, semente, 0)
		ri.build()
		if ri.composition.get("forma", "") == forma:
			return ri
	return null
