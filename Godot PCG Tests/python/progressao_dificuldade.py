import argparse
import math
import os
import random
import unicodedata

import numpy as np
import pandas as pd

RISCO, RUSH, ESCOLHA, ATRASO, BIFURCACAO, RECOMPENSA, TRANSICAO = (
    "risco", "rush", "escolha", "atraso", "bifurcacao", "recompensa", "transicao")
CATEGORIAS = [RISCO, RUSH, BIFURCACAO, ESCOLHA, ATRASO, TRANSICAO, RECOMPENSA]
ALTA, INTER, ALIVIO = 0, 1, 2
FAIXAS = [ALTA, INTER, ALIVIO]
NOME_FAIXA = {ALTA: "alta", INTER: "intermediaria", ALIVIO: "alivio"}
CATEGORIAS_DA_FAIXA = {ALTA: [RISCO, RUSH], INTER: [BIFURCACAO, ESCOLHA, ATRASO], ALIVIO: [RECOMPENSA, TRANSICAO]}
FRACAO_INICIO = {ALTA: 0.15, INTER: 0.40, ALIVIO: 0.45}
FRACAO_TETO = {ALTA: 0.50, INTER: 0.30, ALIVIO: 0.20}
AQUECIMENTO, RITMO_RAMPA, SECOES_RAMPA = 2, 5.0, 30
SEM_ALTA_ANTES, MAX_ALTAS_SEGUIDAS, MAX_SEM_ALIVIO = 2, 2, 5
RUIDO = 1.5
PENALIDADE_REPETICAO, PENALIDADE_JANELA, TAMANHO_JANELA = 0.05, 0.4, 4


def progresso(n):
    if n <= AQUECIMENTO:
        return 0.0
    vao = math.log(1.0 + (SECOES_RAMPA - AQUECIMENTO) / RITMO_RAMPA)
    return min(math.log(1.0 + (n - AQUECIMENTO) / RITMO_RAMPA) / vao, 1.0)


def fracoes_alvo(n):
    p = progresso(n)
    f = {t: FRACAO_INICIO[t] + (FRACAO_TETO[t] - FRACAO_INICIO[t]) * p for t in FAIXAS}
    if n < SEM_ALTA_ANTES:
        resto = f[INTER] + f[ALIVIO]
        f[INTER] /= resto
        f[ALIVIO] /= resto
        f[ALTA] = 0.0
    return f


def sequencia_de_categorias(semente, n_secoes):
    rng = random.Random(semente)
    esperado = {t: 0.0 for t in FAIXAS}
    escolhido = {t: 0 for t in FAIXAS}
    altas_seguidas = sem_alivio = 0
    ultima = ""
    janela = []
    saida = []
    for n in range(n_secoes):
        if n == 0:
            for t in FAIXAS:
                esperado[t] = rng.random() - 0.5
        alvo = fracoes_alvo(n)
        for t in FAIXAS:
            esperado[t] += alvo[t]
        permitidas = list(FAIXAS)
        if n < SEM_ALTA_ANTES or altas_seguidas >= MAX_ALTAS_SEGUIDAS:
            permitidas.remove(ALTA)
        if sem_alivio >= MAX_SEM_ALIVIO:
            permitidas = [ALIVIO]
        faixa = max(permitidas, key=lambda t: esperado[t] - escolhido[t] + RUIDO * rng.random())
        pesos = {}
        for c in CATEGORIAS_DA_FAIXA[faixa]:
            w = 1.0
            if c == ultima:
                w *= PENALIDADE_REPETICAO
            for passada in janela:
                if passada == c:
                    w *= PENALIDADE_JANELA
            pesos[c] = w
        sorteio = rng.random() * sum(pesos.values())
        acumulado = 0.0
        categoria = CATEGORIAS_DA_FAIXA[faixa][-1]
        for c, w in pesos.items():
            acumulado += w
            if sorteio <= acumulado:
                categoria = c
                break
        escolhido[faixa] += 1
        altas_seguidas = altas_seguidas + 1 if faixa == ALTA else 0
        sem_alivio = 0 if faixa == ALIVIO else sem_alivio + 1
        janela = (janela + [categoria])[-TAMANHO_JANELA:]
        ultima = categoria
        saida.append(categoria)
    return saida


MAPA_DO_EVENTO = ("base bifurcacao escolha rush recompensa risco atraso recompensa escolha rush "
                  "recompensa transicao risco transicao risco bifurcacao recompensa bifurcacao "
                  "recompensa rush atraso escolha transicao escolha risco recompensa bifurcacao "
                  "recompensa escolha atraso bifurcacao transicao risco escolha recompensa rush "
                  "recompensa bifurcacao transicao risco escolha rush recompensa").split()


def sem_acento(texto):
    return unicodedata.normalize("NFKD", texto).encode("ascii", "ignore").decode().lower()


def taxas_do_evento(caminho_csv, incluir_secao_1):
    df = pd.read_csv(caminho_csv)
    proc = df[(df.modo_mapa == "procedural") & (df.secao_indice >= 0)]
    for indice, nome in proc.groupby("secao_indice").secao_nome.first().items():
        if nome == "Base":
            assert indice == 0
            continue
        cat = sem_acento(nome.split("_")[-1])
        assert MAPA_DO_EVENTO[indice] == cat, f"secao {indice}: csv diz {cat}, mapa diz {MAPA_DO_EVENTO[indice]}"
    n = len(proc)
    mortes = proc.secao_indice.value_counts().reindex(range(len(MAPA_DO_EVENTO)), fill_value=0)
    chegaram = n - mortes.cumsum().shift(1, fill_value=0)
    tabela = pd.DataFrame({"categoria": MAPA_DO_EVENTO, "chegaram": chegaram, "mortes": mortes})
    tabela = tabela[tabela.categoria != "base"]
    if not incluir_secao_1:
        tabela = tabela[tabela.index != 1]
    por_cat = tabela.groupby("categoria")[["mortes", "chegaram"]].sum().reindex(CATEGORIAS)
    por_cat["taxa"] = por_cat.mortes / por_cat.chegaram
    return por_cat


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("csv")
    ap.add_argument("--sementes", type=int, default=5000)
    ap.add_argument("--secoes", type=int, default=40)
    ap.add_argument("--bootstrap", type=int, default=1000)
    ap.add_argument("--incluir-secao-1", action="store_true")
    ap.add_argument("--saida", default="resultados_progressao")
    a = ap.parse_args()
    os.makedirs(a.saida, exist_ok=True)

    taxas = taxas_do_evento(a.csv, a.incluir_secao_1)
    print("TAXA DE MORTE POR CATEGORIA NO EVENTO" + (" (com a secao 1)" if a.incluir_secao_1 else " (sem a secao 1)"))
    for c, r in taxas.iterrows():
        print(f"  {c:11s} {int(r.mortes):3d} mortes / {int(r.chegaram):3d} passagens = {100 * r.taxa:5.1f}%")

    idx = {c: i for i, c in enumerate(CATEGORIAS)}
    seq = np.array([[idx[c] for c in sequencia_de_categorias(s, a.secoes)] for s in range(a.sementes)])
    p_cat = np.stack([(seq == i).mean(axis=0) for i in range(len(CATEGORIAS))], axis=1)
    m = taxas.taxa.to_numpy()
    prevista = p_cat @ m

    alta_idx = [idx[RISCO], idx[RUSH]]
    alivio_idx = [idx[RECOMPENSA], idx[TRANSICAO]]
    e_alta = np.isin(seq, alta_idx)
    e_alivio = np.isin(seq, alivio_idx)
    viol_inicio = int(e_alta[:, :SEM_ALTA_ANTES].any(axis=1).sum())
    viol_seguidas = viol_sem_alivio = 0
    for s in range(a.sementes):
        seguidas = sem = 0
        for k in range(a.secoes):
            seguidas = seguidas + 1 if e_alta[s, k] else 0
            sem = 0 if e_alivio[s, k] else sem + 1
            viol_seguidas += seguidas > MAX_ALTAS_SEGUIDAS
            viol_sem_alivio += sem > MAX_SEM_ALIVIO

    gen = np.random.default_rng(141257)
    n_pass = taxas.chegaram.to_numpy().astype(int)
    m_boot = gen.binomial(n_pass, m, size=(a.bootstrap, len(m))) / n_pass
    curvas = m_boot @ p_cat.T
    ic_inf, ic_sup = np.percentile(curvas, [2.5, 97.5], axis=0)

    blocos = [(i, min(i + 9, a.secoes)) for i in range(1, a.secoes + 1, 10)]
    media_bloco = lambda curva, b: curva[..., b[0] - 1:b[1]].mean(axis=-1)
    print(f"\nTAXA DE MORTE PREVISTA ({a.sementes} sementes, secoes 1 a {a.secoes})")
    for b in blocos:
        bi, bs = np.percentile(media_bloco(curvas, b), [2.5, 97.5])
        print(f"  secoes {b[0]:2d}-{b[1]:2d}: {100 * media_bloco(prevista, b):5.1f}%  (IC95% {100 * bi:4.1f} a {100 * bs:4.1f})"
              f"   alta tensao: {100 * e_alta[:, b[0] - 1:b[1]].mean():4.1f}%")
    dif = media_bloco(curvas, blocos[-1]) - media_bloco(curvas, blocos[0])
    di, ds = np.percentile(dif, [2.5, 97.5])
    d0 = media_bloco(prevista, blocos[-1]) - media_bloco(prevista, blocos[0])
    print(f"\n  diferenca ultimo - primeiro bloco: {100 * d0:+.1f} pontos (IC95% {100 * di:+.1f} a {100 * ds:+.1f})")
    print("  conclusao:", "a dificuldade prevista AUMENTA com o avanco" if di > 0 else "o aumento NAO e distinguivel da incerteza das taxas do evento")

    por_semente = m[seq]
    sobe = (media_bloco(por_semente, blocos[-1]) > media_bloco(por_semente, blocos[0])).mean()
    print(f"  sementes em que o ultimo bloco e mais dificil que o primeiro: {100 * sobe:.1f}%")

    evento = np.array([m[idx[c]] for c in MAPA_DO_EVENTO[1:a.secoes + 1]])
    print("\nREFERENCIA: SEMENTE 141257 (seletor antigo)")
    for b in blocos:
        print(f"  secoes {b[0]:2d}-{b[1]:2d}: {100 * evento[b[0] - 1:b[1]].mean():5.1f}%")

    print(f"\nREGRAS DE RITMO: alta nas {SEM_ALTA_ANTES} primeiras: {viol_inicio} | mais de {MAX_ALTAS_SEGUIDAS} altas seguidas: "
          f"{viol_seguidas} | mais de {MAX_SEM_ALIVIO} sem alivio: {viol_sem_alivio}")

    pd.DataFrame({
        "secao": np.arange(1, a.secoes + 1),
        "alta_alvo": [fracoes_alvo(n)[ALTA] for n in range(a.secoes)],
        "alta_simulada": e_alta.mean(axis=0),
        "taxa_prevista": prevista,
        "ic95_inf": ic_inf,
        "ic95_sup": ic_sup,
    }).round(4).to_csv(os.path.join(a.saida, "taxa_prevista_por_secao.csv"), index=False)
    taxas.round(4).to_csv(os.path.join(a.saida, "taxa_por_categoria_evento.csv"))
    try:
        import matplotlib
        matplotlib.use("Agg")
        import matplotlib.pyplot as plt
        x = np.arange(1, a.secoes + 1)
        fig, ax = plt.subplots(figsize=(8, 4))
        ax.fill_between(x, 100 * ic_inf, 100 * ic_sup, alpha=0.25, label="IC 95% (incerteza do evento)")
        ax.plot(x, 100 * prevista, marker="o", ms=3, label="taxa de morte prevista")
        ax.set_xlabel("seção da partida")
        ax.set_ylabel("taxa de morte prevista (%)")
        ax.set_ylim(0, None)
        ax.legend(frameon=False)
        fig.tight_layout()
        fig.savefig(os.path.join(a.saida, "taxa_prevista_por_secao.png"), dpi=150)
    except ImportError:
        pass
    print(f"\narquivos em {a.saida}/")


if __name__ == "__main__":
    main()
