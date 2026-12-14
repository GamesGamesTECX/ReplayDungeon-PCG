import csv, sys, math, random, collections
CAT = {"bifurcacao":"Bifurcação","escolha":"Escolha","rush":"Pressa","recompensa":"Recompensa",
       "risco":"Risco","atraso":"Atraso","transicao":"Transição"}
FAIXA = {"Pressa":"alta","Risco":"alta","Bifurcação":"intermediária","Escolha":"intermediária",
         "Atraso":"intermediária","Recompensa":"alívio","Transição":"alívio"}
rows = [r for r in csv.DictReader(open(sys.argv[1], encoding="utf-8")) if r["modo_mapa"] == "procedural"]

MAPA = open(sys.argv[2], encoding="utf-8").read().split()
MAPA = ["Pressa" if x == "Rush" else x for x in MAPA]
nome = {k: MAPA[k] for k in range(len(MAPA))}
for r in rows:
    k = int(r["secao_indice"])
    if k > 0: assert CAT[r["secao_nome"].split("_")[-1]] == MAPA[k], (k, r["secao_nome"], MAPA[k])
def cat_da(k):
    return MAPA[k]

def taxas(rs):
    d = collections.Counter(int(r["secao_indice"]) for r in rs)
    kmax = max(d) if d else 0
    c = {}
    acc = 0
    for k in range(kmax, -1, -1):
        acc += d.get(k, 0); c[k] = acc
    return d, c

def wilson(x, n, z=1.96):
    if n == 0: return (float("nan"),)*2
    p = x/n; den = 1 + z*z/n
    cen = (p + z*z/(2*n))/den; half = z*math.sqrt(p*(1-p)/n + z*z/(4*n*n))/den
    return cen-half, cen+half

def por_categoria(rs, excluir=(0, 1)):
    d, c = taxas(rs)
    tab = collections.defaultdict(lambda: [0, 0, collections.Counter()])
    for k in c:
        if k in excluir: continue
        if k not in nome: continue
        ct = cat_da(k)
        if ct == "Base": continue
        tab[ct][0] += d.get(k, 0); tab[ct][1] += c[k]; tab[ct][2][k] += c[k]
    return tab

def por_faixa(tab):
    f = collections.defaultdict(lambda: [0, 0])
    for ct, (m, p, _) in tab.items():
        f[FAIXA[ct]][0] += m; f[FAIXA[ct]][1] += p
    return f

def mostra(titulo, rs, excluir=(0, 1)):
    tab = por_categoria(rs, excluir)
    print(f"\n=== {titulo}: {len(rs)} partidas, {len(set(r['participante'] for r in rs))} sessões")
    print(f"{'categoria':12s} {'faixa':14s} {'pass':>5s} {'mort':>5s} {'taxa':>6s}  {'IC95 Wilson':>14s}  seção dominante")
    for ct in ["Pressa","Risco","Bifurcação","Escolha","Atraso","Transição","Recompensa"]:
        if ct not in tab: continue
        m, p, ps = tab[ct]; lo, hi = wilson(m, p)
        k, pk = ps.most_common(1)[0]
        print(f"{ct:12s} {FAIXA[ct]:14s} {p:5d} {m:5d} {100*m/p:6.1f}  {100*lo:5.1f} a {100*hi:5.1f}   seção {k} ({pk} de {p}, {100*pk/p:.0f}%)")
    f = por_faixa(tab)
    for fx in ["alta","intermediária","alívio"]:
        m, p = f[fx]; lo, hi = wilson(m, p)
        print(f"  FAIXA {fx:14s} {p:5d} {m:5d} {100*m/p:6.1f}  {100*lo:5.1f} a {100*hi:5.1f}")
    obs = [[f[x][0], f[x][1]-f[x][0]] for x in ["alta","intermediária","alívio"]]
    tot = sum(map(sum, obs)); col = [sum(o[j] for o in obs) for j in range(2)]
    chi = sum((obs[i][j] - sum(obs[i])*col[j]/tot)**2 / (sum(obs[i])*col[j]/tot) for i in range(3) for j in range(2))
    print(f"  qui-quadrado entre faixas = {chi:.1f} (2 g.l.)")
    return tab

d, c = taxas(rows)
print("partidas que chegaram a cada seção (0 a 6):", [c[k] for k in range(7)])
print("mortes na seção 1 por causa:", collections.Counter(r["causa"] for r in rows if r["secao_indice"] == "1"))
print("mortes na Base por causa:", collections.Counter(r["causa"] for r in rows if r["secao_indice"] == "0"))
s1 = [r for r in rows if r["secao_indice"] == "1"]
print("mortes na seção 1 por tentativa:", sorted(collections.Counter(min(int(r["tentativa"]), 6) for r in s1).items()))
print("fileira das quedas na seção 1:", sorted(collections.Counter(int(r["secao_linha"]) for r in s1 if r["causa"] == "FALL").items()))
for nomeg, filtro in [("1a tentativa", lambda r: r["tentativa"] == "1"), ("tentativas 2+", lambda r: r["tentativa"] != "1")]:
    rr = [r for r in rows if filtro(r)]; dd, cc = taxas(rr)
    print(f"seção 1, {nomeg}: {dd.get(1,0)} de {cc.get(1,0)} = {100*dd.get(1,0)/cc.get(1,1):.1f}%")

tab_base = mostra("PRINCIPAL (sem Base e seção 1)", rows)
mostra("COM A SEÇÃO 1", rows, excluir=(0,))
mostra("SÓ MODO LIVRE", [r for r in rows if r["modo_jogo"] == "livre"])
mostra("SÓ PRIMEIRA TENTATIVA", [r for r in rows if r["tentativa"] == "1"])
mostra("TENTATIVAS 1 A 3", [r for r in rows if int(r["tentativa"]) <= 3])
mostra("TENTATIVAS 4 EM DIANTE", [r for r in rows if int(r["tentativa"]) >= 4])
mostra("SEM AS SEÇÕES 2 A 5 (SÓ DA 6 EM DIANTE)", rows, excluir=(0,1,2,3,4,5))

pesq = set(r["participante"] for r in rows if r["modo_jogo"] == "pesquisa")
print("\nsessões do modo de pesquisa no mapa gerado:", len(pesq), "partidas registradas nelas:", sum(1 for r in rows if r["modo_jogo"]=="pesquisa"))
print("sessões por modo:", collections.Counter(r["modo_jogo"] for r in {r["participante"]: r for r in rows}.values()))
print("partidas por sessão: média", round(len(rows)/len(set(r['participante'] for r in rows)),2))

ses = collections.defaultdict(list)
for r in rows: ses[r["participante"]].append(r)
chaves = sorted(ses)
random.seed(20261212)
B = 2000
amostras = collections.defaultdict(list); faixas = collections.defaultdict(list); dif = []
for b in range(B):
    rr = []
    for _ in chaves: rr += ses[random.choice(chaves)]
    tab = por_categoria(rr); f = por_faixa(tab)
    for ct, (m, p, _) in tab.items():
        if p: amostras[ct].append(m/p)
    for fx, (m, p) in f.items():
        if p: faixas[fx].append(m/p)
def q(v, a): v = sorted(v); return v[int(a*(len(v)-1))]
print(f"\nBOOTSTRAP POR SESSÃO ({B} reamostragens), IC 95% percentil:")
for ct in ["Pressa","Risco","Bifurcação","Escolha","Atraso","Transição","Recompensa"]:
    v = amostras[ct]; print(f"  {ct:12s} {100*q(v,.025):5.1f} a {100*q(v,.975):5.1f}  (n={len(v)})")
for fx in ["alta","intermediária","alívio"]:
    v = faixas[fx]; print(f"  FAIXA {fx:14s} {100*q(v,.025):5.1f} a {100*q(v,.975):5.1f}")
ok = sum(1 for i in range(B) if faixas["alta"][i] > faixas["intermediária"][i] > faixas["alívio"][i])
print(f"  ordem alta > intermediária > alívio em {100*ok/B:.1f}% das reamostragens")
