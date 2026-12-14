import csv, collections
CATS = ["risco", "rush", "bifurcacao", "escolha", "atraso", "transicao", "recompensa"]
NOME = {"risco": "Risco", "rush": "Pressa", "bifurcacao": "Bifurcação", "escolha": "Escolha",
        "atraso": "Atraso", "transicao": "Transição", "recompensa": "Recompensa"}
FAIXA = {"risco": "alta", "rush": "alta", "bifurcacao": "inter", "escolha": "inter", "atraso": "inter",
         "transicao": "alivio", "recompensa": "alivio"}

def carrega(caminho_csv, caminho_mapa):
    rows = [r for r in csv.DictReader(open(caminho_csv, encoding="utf-8")) if r["modo_mapa"] == "procedural"]
    mapa = open(caminho_mapa, encoding="utf-8").read().split()
    tr = {"Base": "base", "Bifurcação": "bifurcacao", "Escolha": "escolha", "Rush": "rush", "Recompensa": "recompensa",
          "Risco": "risco", "Atraso": "atraso", "Transição": "transicao"}
    return rows, [tr[x] for x in mapa]

def mortes_por_secao(rows):
    return collections.Counter(int(r["secao_indice"]) for r in rows)

def taxas_categoria(d, mapa, excluir=(0, 1)):
    kmax = max(d) if d else 0
    acc = 0; c = {}
    for k in range(kmax, -1, -1):
        acc += d.get(k, 0); c[k] = acc
    out = {x: [0, 0] for x in CATS}
    for k, ck in c.items():
        if k in excluir or k >= len(mapa) or mapa[k] == "base": continue
        out[mapa[k]][0] += d.get(k, 0); out[mapa[k]][1] += ck
    return out

def vetor_taxas(t):
    return [t[x][0] / t[x][1] if t[x][1] else 0.0 for x in CATS]

def sessoes(rows):
    s = collections.defaultdict(collections.Counter)
    for r in rows: s[r["participante"]][int(r["secao_indice"])] += 1
    return [s[k] for k in sorted(s)]
