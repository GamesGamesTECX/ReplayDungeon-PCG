extends SceneTree
func _init() -> void:
	var semente := 654027
	var sel := SectionSelector.new()
	sel.reset(); sel.seed_with(semente)
	var linhas: Array = ["secao;soma_alta;soma_inter;soma_alivio;rec_alta;rec_inter;rec_alivio;altas_seguidas;sem_alivio;ultimas;escolhida"]
	for k in range(40):
		var antes := [sel.expected_count[0], sel.expected_count[1], sel.expected_count[2]]
		var rec := [sel.picked_count[0], sel.picked_count[1], sel.picked_count[2]]
		var hs := sel.high_streak; var sr := sel.since_relief
		var ult := "|".join(sel.recent_history)
		var cat := sel.choose_and_register_category()
		linhas.append("%d;%.6f;%.6f;%.6f;%d;%d;%d;%d;%d;%s;%s" % [k+1, sel.expected_count[0], sel.expected_count[1], sel.expected_count[2], rec[0], rec[1], rec[2], hs, sr, ult, cat])
	var f := FileAccess.open("res://testes/saida/estado_seletor_654027.csv", FileAccess.WRITE)
	f.store_string("\n".join(linhas) + "\n"); f.close()
	sel.free()
	quit()
