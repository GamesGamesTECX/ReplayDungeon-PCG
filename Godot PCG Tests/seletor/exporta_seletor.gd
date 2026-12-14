extends SceneTree
const N_SECOES: int = 40
const ENTRADA_INICIAL: int = 22
const Z_INICIAL: int = -10
const FLOOR_Y: int = 0
const FLOOR_MESH: int = 1

func _criar(cat: String, ex: int, cz: int, semente: int, k: int) -> BaseSection:
	match cat:
		"transicao":	return TransicaoSection.new(ex, cz, semente, k, FLOOR_Y, FLOOR_MESH)
		"recompensa":	return RecompensaSection.new(ex, cz, semente, k, FLOOR_Y, FLOOR_MESH)
		"atraso":		return AtrasoSection.new(ex, cz, semente, k, FLOOR_Y, FLOOR_MESH)
		"risco":		return RiscoSection.new(ex, cz, semente, k, FLOOR_Y, FLOOR_MESH)
		"rush":			return RushSection.new(ex, cz, semente, k, FLOOR_Y, FLOOR_MESH)
		"escolha":		return EscolhaSection.new(ex, cz, semente, k, FLOOR_Y, FLOOR_MESH)
		"bifurcacao":	return BifurcacaoSection.new(ex, cz, semente, k, FLOOR_Y, FLOOR_MESH)
	return TransicaoSection.new(ex, cz, semente, k, FLOOR_Y, FLOOR_MESH)

func _max_abs_z(res: Dictionary) -> int:
	var m: int = 0
	for cd in res["cells"]:
		m = maxi(m, absi(cd["cell"].z))
	return m

func _initialize() -> void:
	var n_seq: int = 5000
	var n_tempo: int = 250
	var args := OS.get_cmdline_user_args()
	var out_seq: String = args[0]
	var out_tempo: String = args[1]
	var sel := SectionSelector.new()
	var f := FileAccess.open(out_seq, FileAccess.WRITE)
	for semente in range(1, n_seq + 1):
		sel.reset()
		sel.seed_with(semente)
		var cats: Array = []
		for k in range(N_SECOES):
			cats.append(sel.choose_and_register_category())
		f.store_line(str(semente) + "," + ",".join(cats))
	f.close()
	var g := FileAccess.open(out_tempo, FileAccess.WRITE)
	g.store_line("semente,k,categoria,microssegundos")
	for semente in range(1, n_tempo + 1):
		sel.reset()
		sel.seed_with(semente)
		var ex: int = ENTRADA_INICIAL
		var cz: int = Z_INICIAL
		for k in range(N_SECOES):
			var cat: String = sel.choose_and_register_category()
			var s: BaseSection = _criar(cat, ex, cz, semente, k)
			var t0: int = Time.get_ticks_usec()
			var res: Dictionary = s.build()
			var dt: int = Time.get_ticks_usec() - t0
			g.store_line("%d,%d,%s,%d" % [semente, k, cat, dt])
			ex = res["exit_x"]
			cz = -(_max_abs_z(res) + 1)
	g.close()
	print("ok")
	quit()
