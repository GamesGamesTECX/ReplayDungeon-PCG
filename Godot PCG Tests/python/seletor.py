import os, sys, math, random, collections, importlib.util
AQUI = os.path.dirname(os.path.abspath(__file__))
DADOS = os.path.join(AQUI, "..", "dados")
SAIDA = os.path.join(AQUI, "..", "saida")

import numpy as np
sys.path.insert(0, AQUI)
import taxas as T

spec = importlib.util.spec_from_file_location("pd", os.path.join(AQUI, "progressao_dificuldade.py"))
PD = importlib.util.module_from_spec(spec); spec.loader.exec_module(PD)
CATS = T.CATS; IDX = {c: i for i, c in enumerate(CATS)}
ALTA = {IDX["risco"], IDX["rush"]}; ALIV = {IDX["recompensa"], IDX["transicao"]}
N, S = 40, 5000

rows, mapa = T.carrega(os.path.join(DADOS, "todas_as_mortes.csv"), os.path.join(DADOS, "mapa_141257.txt"))
SES = T.sessoes(rows)
rng_b = np.random.default_rng(20261212)
B = 2000
def taxas_boot(excluir=(0, 1)):
    out = np.zeros((B, 7))
    for b in range(B):
        d = collections.Counter()
        for i in rng_b.integers(0, len(SES), len(SES)): d.update(SES[i])
        out[b] = T.vetor_taxas(T.taxas_categoria(d, mapa, excluir))
    return out
M0 = np.array(T.vetor_taxas(T.taxas_categoria(T.mortes_por_secao(rows), mapa)))
M1 = np.array(T.vetor_taxas(T.taxas_categoria(T.mortes_por_secao(rows), mapa, excluir=(0,))))
MB0 = taxas_boot(); MB1 = taxas_boot(excluir=(0,))
print("taxas por categoria (principal):", {c: round(100*m, 1) for c, m in zip(CATS, M0)})

def freq(seq):
    return np.stack([(seq == i).mean(0) for i in range(7)], axis=1)

def nivel3(seq, M=M0, MB=MB0):
    P = freq(seq); prev = P @ M
    b1, b4 = prev[:10].mean(), prev[30:].mean()
    curvas = MB @ P.T
    dif = curvas[:, 30:].mean(1) - curvas[:, :10].mean(1)
    lo, hi = np.percentile(dif, [2.5, 97.5])
    por_sem = M[seq]
    sobe = (por_sem[:, 30:].mean(1) > por_sem[:, :10].mean(1)).mean()
    return dict(b1=100*b1, b2=100*prev[10:20].mean(), b3=100*prev[20:30].mean(), b4=100*b4,
                sub=100*(b4-b1), lo=100*lo, hi=100*hi, sobe=100*sobe, prev=prev)

def ritmo(seq, alvo_alta=None):
    alta = np.isin(seq, list(ALTA)); ali = np.isin(seq, list(ALIV))
    tres = seis = rep = forc = 0
    for s in range(seq.shape[0]):
        st = sr = 0; t3 = t6 = False
        for k in range(N):
            if sr >= 5: forc += 1
            st = st + 1 if alta[s, k] else 0; sr = 0 if ali[s, k] else sr + 1
            t3 |= st >= 3; t6 |= sr >= 6
        tres += t3; seis += t6
        rep += int((seq[s, 1:] == seq[s, :-1]).sum())
    out = dict(tres=100*tres/seq.shape[0], seis=100*seis/seq.shape[0], rep=100*rep/(seq.shape[0]*(N-1)),
               forc=100*forc/(seq.shape[0]*N), alta1=100*alta[:, :10].mean(), alta4=100*alta[:, 30:].mean(),
               distintas=len({tuple(r) for r in seq.tolist()}))
    if alvo_alta is not None:
        frac = alta.mean(0); out["dev_pos"] = 100*np.abs(frac - alvo_alta).max()
        cum = np.cumsum(alta, 1) - np.cumsum(alvo_alta)[None, :]
        out["dev_part"] = np.abs(cum).max()
        out["dev_part95"] = np.percentile(np.abs(cum).max(1), 95)
    return out

ALVO = np.array([PD.fracoes_alvo(n)[PD.ALTA] for n in range(N)])

god = np.array([[IDX[c] for c in l.strip().split(",")[1:]] for l in open(os.path.join(SAIDA, "seq_godot.csv"))])
py = np.array([[IDX[c] for c in PD.sequencia_de_categorias(s, N)] for s in range(S)])
assert god.shape == py.shape == (S, N)
Pg, Pp = freq(god), freq(py)
print("\n=== EQUIVALENCIA GODOT x PYTHON (5.000 sementes cada) ===")
print("maior diferença de frequência de uma categoria numa posição (pp):", round(100*np.abs(Pg-Pp).max(), 2))
from math import lgamma
def chi2_sf(x, k):
    a = k/2.0; xx = x/2.0
    if x <= 0: return 1.0
    term = math.exp(-xx + a*math.log(xx) - lgamma(a+1)); s = term; n = 1
    while term > 1e-15*s:
        term *= xx/(a+n); s += term; n += 1
    return 1 - s
ps = []
for k in range(N):
    og = np.bincount(god[:, k], minlength=7); op = np.bincount(py[:, k], minlength=7)
    cols = [(og[i], op[i]) for i in range(7) if og[i] + op[i] > 0]
    tot = 2*S; chi = 0
    for a, b in cols:
        e = (a+b)/2; chi += (a-e)**2/e + (b-e)**2/e
    ps.append(chi2_sf(chi, len(cols)-1))
ps = np.array(ps)
print("posições com p < 0,05:", int((ps < .05).sum()), "de 40 | p < 0,01:", int((ps < .01).sum()), "| menor p:", round(ps.min(), 4))
for nome, seq in [("godot", god), ("python", py)]:
    r = ritmo(seq, ALVO); n3 = nivel3(seq)
    print(f"{nome:7s} alta 1-10 {r['alta1']:.1f}% 31-40 {r['alta4']:.1f}% | desvio máx posição {r['dev_pos']:.1f} pp | desvio máx partida {r['dev_part']:.2f} seções | "
          f"3+ altas seguidas {r['tres']:.1f}% | 6+ sem alívio {r['seis']:.1f}% | repete categoria {r['rep']:.2f}% | alívio forçado {r['forc']:.2f}% | distintas {r['distintas']}")
    print(f"        nível 3: {n3['b1']:.1f} / {n3['b2']:.1f} / {n3['b3']:.1f} / {n3['b4']:.1f}  subida {n3['sub']:+.1f} (IC sessão {n3['lo']:+.1f} a {n3['hi']:+.1f}) | sobe em {n3['sobe']:.1f}% das sementes")
n3s1 = nivel3(py, M1, MB1)
print(f"python com a seção 1: subida {n3s1['sub']:+.1f} (IC sessão {n3s1['lo']:+.1f} a {n3s1['hi']:+.1f}); {n3s1['b1']:.1f} -> {n3s1['b4']:.1f}")
n3g1 = nivel3(god, M1, MB1)
print(f"godot com a seção 1: subida {n3g1['sub']:+.1f} (IC sessão {n3g1['lo']:+.1f} a {n3g1['hi']:+.1f})")
n_pass = np.array([T.taxas_categoria(T.mortes_por_secao(rows), mapa)[c][1] for c in CATS])
mpar = np.random.default_rng(141257).binomial(n_pass, M0, size=(1000, 7)) / n_pass
cur = mpar @ Pp.T; dpar = cur[:, 30:].mean(1) - cur[:, :10].mean(1)
print("IC antigo (paramétrico, por passagem):", np.round(100*np.percentile(dpar, [2.5, 97.5]), 1))

print("\n=== LINHAS DE BASE ===")
rb = np.random.default_rng(7)
uni = rb.integers(0, 7, size=(S, N))
MAN = {"rush": 13, "atraso": 11, "risco": 9, "bifurcacao": 9, "transicao": 7, "escolha": 7, "recompensa": 3}
pman = np.array([MAN[c] for c in CATS], float); pman /= pman.sum()
orig = rb.choice(7, size=(S, N), p=pman)
pond = np.zeros((S, N), int)
for k in range(N):
    f = PD.fracoes_alvo(k)
    pk = np.zeros(7)
    for t, cs in PD.CATEGORIAS_DA_FAIXA.items():
        for c in cs: pk[IDX[c]] = f[t]/len(cs)
    pond[:, k] = rb.choice(7, size=S, p=pk)
for nome, seq in [("seletor (python)", py), ("uniforme 1/7", uni), ("original 59 seções", orig), ("ponderado pelo alvo", pond)]:
    r = ritmo(seq, ALVO); n3 = nivel3(seq)
    print(f"{nome:20s} prev {n3['b1']:.1f} -> {n3['b4']:.1f} subida {n3['sub']:+.1f} (IC {n3['lo']:+.1f} a {n3['hi']:+.1f}) | alta {r['alta1']:.0f}% -> {r['alta4']:.0f}% | "
          f"desvio partida (95%) {r['dev_part95']:.1f} máx {r['dev_part']:.1f} | 3+ altas {r['tres']:.0f}% | 6+ sem alívio {r['seis']:.0f}% | repete {r['rep']:.1f}%")

def seq_param(semente, ritmo_rampa=5.0, linear=False, ruido=1.5, saldo=0.5, pen_rep=0.05, pen_jan=0.4, ini=None, fim=None):
    ini = ini or PD.FRACAO_INICIO; fim = fim or PD.FRACAO_TETO
    def prog(n):
        if n <= PD.AQUECIMENTO: return 0.0
        if linear: return min((n - PD.AQUECIMENTO) / (PD.SECOES_RAMPA - PD.AQUECIMENTO), 1.0)
        vao = math.log(1.0 + (PD.SECOES_RAMPA - PD.AQUECIMENTO) / ritmo_rampa)
        return min(math.log(1.0 + (n - PD.AQUECIMENTO) / ritmo_rampa) / vao, 1.0)
    def alvo(n):
        p = prog(n); f = {t: ini[t] + (fim[t] - ini[t]) * p for t in PD.FAIXAS}
        if n < PD.SEM_ALTA_ANTES:
            resto = f[PD.INTER] + f[PD.ALIVIO]; f[PD.INTER] /= resto; f[PD.ALIVIO] /= resto; f[PD.ALTA] = 0.0
        return f
    rng = random.Random(semente)
    esp = {t: 0.0 for t in PD.FAIXAS}; esc = {t: 0 for t in PD.FAIXAS}
    seg = sem = 0; ult = ""; jan = []; out = []
    for n in range(N):
        if n == 0:
            for t in PD.FAIXAS: esp[t] = (rng.random() - 0.5) * (saldo / 0.5)
        a = alvo(n)
        for t in PD.FAIXAS: esp[t] += a[t]
        perm = list(PD.FAIXAS)
        if n < PD.SEM_ALTA_ANTES or seg >= PD.MAX_ALTAS_SEGUIDAS: perm.remove(PD.ALTA)
        if sem >= PD.MAX_SEM_ALIVIO: perm = [PD.ALIVIO]
        fx = max(perm, key=lambda t: esp[t] - esc[t] + ruido * rng.random())
        pes = {}
        for c in PD.CATEGORIAS_DA_FAIXA[fx]:
            w = 1.0
            if c == ult: w *= pen_rep
            for p_ in jan:
                if p_ == c: w *= pen_jan
            pes[c] = w
        so = rng.random() * sum(pes.values()); ac = 0.0; cat = PD.CATEGORIAS_DA_FAIXA[fx][-1]
        for c, w in pes.items():
            ac += w
            if so <= ac: cat = c; break
        esc[fx] += 1; seg = seg + 1 if fx == PD.ALTA else 0; sem = 0 if fx == PD.ALIVIO else sem + 1
        jan = (jan + [cat])[-PD.TAMANHO_JANELA:]; ult = cat; out.append(IDX[cat])
    return out, alvo
assert all(seq_param(s)[0] == py[s].tolist() for s in range(200))
print("\n=== SENSIBILIDADE (5.000 sementes cada) ===")
A, I, L = PD.ALTA, PD.INTER, PD.ALIVIO
var = [("valores do projeto", {}),
       ("constante 2,5", dict(ritmo_rampa=2.5)), ("constante 10", dict(ritmo_rampa=10.0)), ("subida linear", dict(linear=True)),
       ("acréscimo 0", dict(ruido=0.0)), ("acréscimo 0,75", dict(ruido=0.75)), ("acréscimo 3", dict(ruido=3.0)),
       ("saldo 0", dict(saldo=0.0)), ("saldo ±1", dict(saldo=1.0)),
       ("sem pesos (1 e 1)", dict(pen_rep=1.0, pen_jan=1.0)), ("pesos 0,2 e 0,7", dict(pen_rep=0.2, pen_jan=0.7)),
       ("início 10/40/50", dict(ini={A: .10, I: .40, L: .50})), ("início 25/40/35", dict(ini={A: .25, I: .40, L: .35})),
       ("fim 40/35/25", dict(fim={A: .40, I: .35, L: .25})), ("fim 60/25/15", dict(fim={A: .60, I: .25, L: .15}))]
for nome, kw in var:
    res = [seq_param(s, **kw) for s in range(S)]
    seq = np.array([r[0] for r in res]); alvo = res[0][1]
    al = np.array([alvo(n)[A] for n in range(N)])
    r = ritmo(seq, al); n3 = nivel3(seq)
    print(f"{nome:20s} {n3['b1']:5.1f} {n3['b4']:5.1f} {n3['sub']:+5.1f} ({n3['lo']:+.1f} a {n3['hi']:+.1f}) | dev pos {r['dev_pos']:4.1f} pp | dev partida máx {r['dev_part']:4.2f} | "
          f"forçado {r['forc']:4.2f}% | repete {r['rep']:4.2f}% | distintas {r['distintas']}")
