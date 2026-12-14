import sys, statistics
from collections import deque
DIRS = [(1,0),(-1,0),(0,1),(0,-1)]

def resolvedor(rows, boxes):
    start = ((0,-1), frozenset(boxes))
    seen = {start}; frontier = [start]; pushes = 0
    while pushes <= 8:
        if len(seen) > 6000: return -1, len(seen)
        queue = list(frontier); closure = []; head = 0
        while head < len(queue):
            p, bx = queue[head]; head += 1; closure.append((p, bx))
            if p[1] >= rows: return pushes, len(seen)
            for dx, dy in DIRS:
                np = (p[0]+dx, p[1]+dy)
                if abs(np[0]) > 1 or np[1] < -1 or np[1] > rows or np in bx: continue
                st = (np, bx)
                if st in seen: continue
                seen.add(st); queue.append(st)
        nxt = []
        for p, bx in closure:
            for dx, dy in DIRS:
                np = (p[0]+dx, p[1]+dy)
                if abs(np[0]) > 1 or np[1] < -1 or np[1] > rows or np not in bx: continue
                nb = (np[0]+dx, np[1]+dy)
                if nb[1] < -1 or nb[1] > rows: continue
                if abs(nb[0]) <= 1 and nb in bx: continue
                nbx = set(bx); nbx.discard(np)
                if abs(nb[0]) <= 1: nbx.add(nb)
                st = (np, frozenset(nbx))
                if st in seen: continue
                seen.add(st); nxt.append(st)
        if not nxt: return -1, len(seen)
        frontier = nxt; pushes += 1
    return -1, len(seen)

def sucessores(rows, st):
    p, bx = st
    for dx, dy in DIRS:
        np = (p[0]+dx, p[1]+dy)
        if abs(np[0]) > 1 or np[1] < -1 or np[1] > rows: continue
        if np not in bx:
            yield (np, bx), 0
        else:
            nb = (np[0]+dx, np[1]+dy)
            if nb[1] < -1 or nb[1] > rows: continue
            if abs(nb[0]) <= 1 and nb in bx: continue
            nbx = set(bx); nbx.discard(np)
            if abs(nb[0]) <= 1: nbx.add(nb)
            yield (np, frozenset(nbx)), 1

def sem_saida(rows, boxes, limite=300000):
    start = ((0,-1), frozenset(boxes))
    dist = {start: 0}; dq = deque([start]); arestas = {}
    while dq:
        st = dq.popleft()
        if st[0][1] >= rows: arestas[st] = []; continue
        lst = []
        for nx, c in sucessores(rows, st):
            lst.append(nx)
            if nx not in dist:
                dist[nx] = dist[st] + c
                if len(dist) > limite: return None
                if c == 0: dq.appendleft(nx)
                else: dq.append(nx)
        arestas[st] = lst
    inv = {}
    for a, lst in arestas.items():
        for b in lst: inv.setdefault(b, []).append(a)
    bons = {st for st in arestas if st[0][1] >= rows}
    dq = deque(bons)
    while dq:
        b = dq.popleft()
        for a in inv.get(b, []):
            if a not in bons: bons.add(a); dq.append(a)
    mortos = [st for st in arestas if st not in bons]
    menor = min((dist[st] for st in mortos), default=None)
    return len(arestas), len(mortos), menor

grupos = []
for i, l in enumerate(open(sys.argv[1])):
    if i == 0: continue
    rows, emp, cx = l.strip().split(';')
    bx = set(tuple(int(v) for v in c.split(':')) for c in cx.split())
    grupos.append((int(rows), int(emp), bx))

estados = []; difere = 0; com_morto = 0; menores = []; total_mortos = 0; total_est = 0; estourou = 0
for rows, emp, bx in grupos:
    e, n = resolvedor(rows, bx)
    if e != emp: difere += 1
    estados.append(n)
    r = sem_saida(rows, bx)
    if r is None: estourou += 1; continue
    ne, nm, menor = r
    total_est += ne; total_mortos += nm
    if nm: com_morto += 1; menores.append(menor)
print('grupos:', len(grupos), '| empurroes diferentes do jogo:', difere)
print('estados vistos pelo resolvedor: mediana %d, maximo %d, acima de 6000: %d' % (statistics.median(estados), max(estados), sum(n > 6000 for n in estados)))
print('grupos com estado sem saida alcancavel: %d de %d (%.1f%%); analise que estourou o limite: %d' % (com_morto, len(grupos), 100*com_morto/len(grupos), estourou))
from collections import Counter
print('menor numero de empurroes para ficar sem saida:', sorted(Counter(menores).items()))
print('estados alcancaveis: %d, sem saida: %d (%.1f%%)' % (total_est, total_mortos, 100*total_mortos/total_est))
print('empurroes minimos dos grupos:', sorted(Counter(g[1] for g in grupos).items()))
