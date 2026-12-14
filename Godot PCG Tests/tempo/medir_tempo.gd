extends Control

const N_SEMENTES: int = 250
const N_SECOES: int = 40
const ENTRADA_INICIAL: int = 22
const Z_INICIAL: int = -10
const FLOOR_Y: int = 0
const FLOOR_MESH: int = 1
const ORCAMENTO_QUADRO_US: int = 40000

var _texto: Label
var _sel: SectionSelector
var _semente: int = 1
var _k: int = 0
var _ex: int = ENTRADA_INICIAL
var _cz: int = Z_INICIAL
var _tempos: PackedInt64Array = PackedInt64Array()
var _cats: PackedStringArray = PackedStringArray()
var _linhas: PackedStringArray = PackedStringArray(["semente,k,categoria,microssegundos"])
var _terminou: bool = false

func _ready() -> void:
	_texto = Label.new()
	_texto.set_anchors_preset(Control.PRESET_FULL_RECT)
	_texto.offset_left = 24
	_texto.offset_top = 24
	_texto.offset_right = -24
	_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto.add_theme_font_size_override("font_size", 26)
	add_child(_texto)
	_sel = SectionSelector.new()
	_nova_semente()
	_texto.text = "Medindo o tempo de geração...\n"

func _nova_semente() -> void:
	_sel.reset()
	_sel.seed_with(_semente)
	_k = 0
	_ex = ENTRADA_INICIAL
	_cz = Z_INICIAL

func _criar(cat: String) -> BaseSection:
	match cat:
		"transicao":	return TransicaoSection.new(_ex, _cz, _semente, _k, FLOOR_Y, FLOOR_MESH)
		"recompensa":	return RecompensaSection.new(_ex, _cz, _semente, _k, FLOOR_Y, FLOOR_MESH)
		"atraso":		return AtrasoSection.new(_ex, _cz, _semente, _k, FLOOR_Y, FLOOR_MESH)
		"risco":		return RiscoSection.new(_ex, _cz, _semente, _k, FLOOR_Y, FLOOR_MESH)
		"rush":			return RushSection.new(_ex, _cz, _semente, _k, FLOOR_Y, FLOOR_MESH)
		"escolha":		return EscolhaSection.new(_ex, _cz, _semente, _k, FLOOR_Y, FLOOR_MESH)
		"bifurcacao":	return BifurcacaoSection.new(_ex, _cz, _semente, _k, FLOOR_Y, FLOOR_MESH)
	return TransicaoSection.new(_ex, _cz, _semente, _k, FLOOR_Y, FLOOR_MESH)

func _uma_secao() -> void:
	var cat: String = _sel.choose_and_register_category()
	var s: BaseSection = _criar(cat)
	var t0: int = Time.get_ticks_usec()
	var res: Dictionary = s.build()
	var dt: int = Time.get_ticks_usec() - t0
	_tempos.append(dt)
	_cats.append(cat)
	_linhas.append("%d,%d,%s,%d" % [_semente, _k, cat, dt])
	_ex = res["exit_x"]
	var m: int = 0
	for cd in res["cells"]:
		m = maxi(m, absi(cd["cell"].z))
	_cz = -(m + 1)
	_k += 1
	if _k >= N_SECOES:
		_semente += 1
		if _semente <= N_SEMENTES:
			_nova_semente()

func _process(_delta: float) -> void:
	if _terminou:
		return
	var inicio: int = Time.get_ticks_usec()
	while _semente <= N_SEMENTES and Time.get_ticks_usec() - inicio < ORCAMENTO_QUADRO_US:
		_uma_secao()
	if _semente <= N_SEMENTES:
		_texto.text = "Medindo o tempo de geração...\n%d de %d seções" % [_tempos.size(), N_SEMENTES * N_SECOES]
		return
	_terminou = true
	_finalizar()

func _percentil(ordenado: Array, p: float) -> float:
	return float(ordenado[int(p * (ordenado.size() - 1))])

func _finalizar() -> void:
	var todos: Array = Array(_tempos)
	todos.sort()
	var soma: float = 0.0
	for v in todos:
		soma += v
	var resumo: String = ""
	resumo += "Aparelho: %s\n" % OS.get_model_name()
	resumo += "Processador: %s (%d núcleos)\n" % [OS.get_processor_name(), OS.get_processor_count()]
	resumo += "Sistema: %s | Godot %s | %s\n" % [OS.get_name(), Engine.get_version_info()["string"], "depuração" if OS.is_debug_build() else "versão final (release)"]
	resumo += "\nSeções medidas: %d\n" % todos.size()
	resumo += "Média: %.2f ms\n" % (soma / todos.size() / 1000.0)
	resumo += "Mediana: %.2f ms\n" % (_percentil(todos, 0.5) / 1000.0)
	resumo += "95%% abaixo de: %.2f ms\n" % (_percentil(todos, 0.95) / 1000.0)
	resumo += "99%% abaixo de: %.2f ms\n" % (_percentil(todos, 0.99) / 1000.0)
	resumo += "Mais lenta: %.1f ms\n" % (float(todos[todos.size() - 1]) / 1000.0)
	var por_cat: Dictionary = {}
	for i in range(_tempos.size()):
		var c: String = _cats[i]
		if not por_cat.has(c) or _tempos[i] > por_cat[c]:
			por_cat[c] = _tempos[i]
	resumo += "\nMais lenta por categoria:\n"
	for c in por_cat.keys():
		resumo += "  %s: %.1f ms\n" % [c, float(por_cat[c]) / 1000.0]
	var f := FileAccess.open("user://tempo_build.csv", FileAccess.WRITE)
	f.store_string("\n".join(_linhas) + "\n")
	f.close()
	var g := FileAccess.open("user://tempo_resumo.txt", FileAccess.WRITE)
	g.store_string(resumo)
	g.close()
	resumo += "\nArquivo completo: %s" % ProjectSettings.globalize_path("user://tempo_build.csv")
	_texto.text = resumo
	print(resumo)
	_sel.free()
	if DisplayServer.get_name() == "headless":
		get_tree().quit()
