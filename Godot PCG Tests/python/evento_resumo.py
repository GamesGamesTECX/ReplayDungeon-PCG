import csv, os, statistics, sys, collections
AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
import taxas as T

DADOS = os.path.join(AQUI, "..", "dados")
CSV = os.path.join(DADOS, "todas_as_mortes.csv")
MAPA = os.path.join(DADOS, "mapa_141257.txt")

todas = list(csv.DictReader(open(CSV, encoding="utf-8")))
_, mapa = T.carrega(CSV, MAPA)

def sessoes(r):
    return {x["participante"] for x in r if x["participante"]}

print("=== PARTIDAS E SESSOES")
for tipo in ("manual", "procedural"):
    r = [x for x in todas if x["modo_mapa"] == tipo]
    pq = [x for x in r if x["modo_jogo"] == "pesquisa"]
    print(f"{tipo:10s} partidas {len(r):5d} sessoes {len(sessoes(r)):4d} | "
          f"modo de pesquisa: partidas {len(pq)} sessoes {len(sessoes(pq))}")
man = sessoes([x for x in todas if x["modo_mapa"] == "manual"])
ger = sessoes([x for x in todas if x["modo_mapa"] == "procedural"])
sem_codigo = sum(1 for x in todas if not x["participante"])
print("partidas sem codigo de sessao:", sem_codigo)
print("sessoes com partidas nos dois tipos de mapa:", len(man & ger))

print("\n=== MEDIANA DA DISTANCIA (FILEIRAS)")
def mediana(r):
    return statistics.median(float(x["distancia"]) for x in r) if r else float("nan")
for rotulo, filtro in (("todas as partidas", lambda x: True), ("sem o modo de pesquisa", lambda x: x["modo_jogo"] == "livre")):
    print(rotulo)
    for tipo in ("procedural", "manual"):
        r = [x for x in todas if x["modo_mapa"] == tipo and filtro(x)]
        t1 = [x for x in r if int(x["tentativa"]) == 1]
        t4 = [x for x in r if int(x["tentativa"]) >= 4]
        print(f"  {tipo:10s} todas {mediana(r):5.1f} | 1a tentativa {mediana(t1):5.1f} | 4a em diante {mediana(t4):5.1f}")

print("\n=== TAXA DE MORTE POR SECAO NO MAPA GERADO (BASE A SECAO 20)")
proc = [x for x in todas if x["modo_mapa"] == "procedural"]
d = T.mortes_por_secao(proc)
chegaram = len(proc)
for k in range(21):
    print(f"secao {k:2d} {mapa[k]:11s} chegaram {chegaram:4d} mortes {d.get(k, 0):4d} taxa {100 * d.get(k, 0) / chegaram if chegaram else 0:5.1f}%")
    chegaram -= d.get(k, 0)

print("\n=== CAUSAS POR CATEGORIA (SECOES 2 EM DIANTE)")
causas = collections.defaultdict(collections.Counter)
origens = collections.defaultdict(collections.Counter)
for x in proc:
    k = int(x["secao_indice"])
    if k >= 2:
        causas[mapa[k]][x["causa"]] += 1
        origens[mapa[k]][x["origem"]] += 1
for c in T.CATS:
    print(f"{T.NOME[c]:11s} total {sum(causas[c].values()):3d} | causa {dict(causas[c])} | origem {dict(origens[c])}")
