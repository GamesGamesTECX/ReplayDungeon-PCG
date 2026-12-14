import os, sys, importlib.util
import numpy as np

AQUI = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("pd", os.path.join(AQUI, "progressao_dificuldade.py"))
sel = importlib.util.module_from_spec(spec)
spec.loader.exec_module(sel)

N_SEMENTES = int(sys.argv[1]) if len(sys.argv) > 1 else 5000
K = int(sys.argv[2]) if len(sys.argv) > 2 else 40
NOME = {sel.ALTA: "alta", sel.INTER: "intermediaria", sel.ALIVIO: "alivio"}
FAIXA_DA = {c: t for t, cs in sel.CATEGORIAS_DA_FAIXA.items() for c in cs}

seqs = [sel.sequencia_de_categorias(s, K) for s in range(N_SEMENTES)]
faixas = np.array([[FAIXA_DA[c] for c in q] for q in seqs])

print(f"{N_SEMENTES} sementes, secoes 1 a {K}")
print("secao " + " ".join(f"{NOME[t]:>13s} alvo/obtida" for t in sel.FAIXAS))
maior = {t: 0.0 for t in sel.FAIXAS}
for n in range(K):
    linha = f"{n + 1:5d} "
    for t in sel.FAIXAS:
        alvo = sel.fracoes_alvo(n)[t]
        obtida = (faixas[:, n] == t).mean()
        maior[t] = max(maior[t], abs(obtida - alvo))
        linha += f"{100 * alvo:13.1f} / {100 * obtida:5.1f}"
    print(linha)
print("maior distancia entre a proporcao obtida e o alvo (pontos percentuais):")
for t in sel.FAIXAS:
    print(f"  {NOME[t]:13s} {100 * maior[t]:.1f}")
print(f"  todas as faixas {100 * max(maior.values()):.1f}")
