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


py = np.array([[IDX[c] for c in PD.sequencia_de_categorias(s, N)] for s in range(S)])
P = freq(py); prev = P @ M0
cur = MB0 @ P.T
lo = np.percentile(cur, 2.5, axis=0); hi = np.percentile(cur, 97.5, axis=0)
fmt = lambda v: " ".join(f"({0.33*n:.2f},{0.16*100*x:.3f})" for n, x in enumerate(v))
print("CENTRAL", fmt(prev)); print("BAIXO", fmt(lo)); print("ALTO", fmt(hi))
