# Godot PCG Tests

Scripts que produziram os resultados da monografia. Os scripts em GDScript rodam o código de geração do jogo, que fica em
`ReplayDungeon/`. Os scripts em Python analisam as partidas do evento e simulam o seletor.

## Como chamar os scripts em GDScript

Na raiz do repositório, no PowerShell:

```powershell
$godot = "C:\Programas\Godot\Godot_v4.2.2-stable_win64_console.exe"
$testes = (Resolve-Path "Godot PCG Tests").Path -replace '\\', '/'
& $godot --headless --path ReplayDungeon --editor --quit
```

A última linha só é necessária na primeira vez, para a Godot registrar as classes do jogo. Depois, cada script é chamado
com `& $godot --headless --path ReplayDungeon --script "$testes/<pasta>/<script>.gd"`. Os arquivos gerados vão para
`saida/`.

| Script | O que faz | Argumentos |
|---|---|---|
| `verificador/verificar_invariantes.gd` | Gera 1.000 partidas de 40 seções, verifica as invariantes I1 a I7 e as regras de ritmo do seletor e grava `saida/invariantes_por_secao.csv`. Leva alguns minutos. | `-- --sementes=1000` |
| `construtores/atraso_stats.gd` | Comprimento do caminho-cobra, tentativas e número de serras em 4.000 seções de Atraso. | |
| `construtores/bif_stats.gd` | Número de ramos, aparência e tipo de cada ramo e sorteios de composição em 4.000 seções de Bifurcação. | |
| `construtores/risco_stats.gd` | Frequência de cada composição do Risco, dos guardiões da arena e das variantes do fogo cruzado em 4.000 seções. | |
| `construtores/larguras.gd` | Distribuição da largura das seções de Atraso, Recompensa e Risco. | |
| `construtores/tentativas_atraso.gd` | Tentativas do caminho-cobra em cada Atraso das 250 sementes usadas na medição de tempo. Grava `saida/tentativas_atraso.csv`. | |
| `construtores/lote_caixas.gd` | Refaz o lote de 1.000 sementes e grava em `saida/grupos_caixas.csv` os grupos de caixas aceitos na Pressa. Usa `captura_rush.gd`. | |
| `seletor/exporta_seletor.gd` | Grava as sequências de categorias do seletor do jogo em 5.000 sementes e o tempo de construção das seções de 250 sementes. | `-- "$testes/saida/seq_godot.csv" "$testes/saida/tempo_build.csv"` |
| `seletor/estado_seletor.gd` | Estado do seletor antes de cada escolha na semente 654027, usado no exemplo de uma decisão do seletor. Grava `saida/estado_seletor_654027.csv`. | |

A cena `tempo/MedirTempo.tscn` não roda pela linha de comando. Copie a pasta `tempo/` para `ReplayDungeon/testes/tempo/`
e rode a cena no editor ou exporte o projeto com ela como cena principal.

## Scripts em Python

Dentro de `python/`, com o ambiente criado a partir de `requirements.txt` e ativado (`..\.venv\Scripts\Activate.ps1`). Os scripts marcados com dados precisam de
`todas_as_mortes.csv` e `mapa_141257.txt` em `dados/`, que não estão no repositório.

| Script | O que faz | Comando |
|---|---|---|
| `evento_resumo.py` (dados) | Partidas e sessões por tipo de mapa, distância percorrida, taxa de morte por seção e causas das mortes por categoria no mapa gerado do evento. | `python evento_resumo.py` |
| `evento.py` (dados) | Taxa de morte por categoria e por faixa de tensão, com intervalos de confiança, recortes dos dados e *bootstrap* por sessão. | `python evento.py ..\dados\todas_as_mortes.csv ..\dados\mapa_141257.txt` |
| `progressao_dificuldade.py` (dados) | Taxa de morte prevista por seção ao aplicar as taxas do evento às sequências do seletor. | `python progressao_dificuldade.py ..\dados\todas_as_mortes.csv --saida ..\saida\progressao` |
| `seletor.py` (dados) | Comparação entre o seletor do jogo e a simulação, previsão com *bootstrap* por sessão, linhas de base e sensibilidade dos parâmetros. Usa `saida/seq_godot.csv`. | `python seletor.py` |
| `fig_curva.py` (dados) | Pontos da curva da taxa de morte prevista e do seu intervalo de confiança. | `python fig_curva.py` |
| `proporcoes.py` | Proporção de cada faixa de tensão em cada seção, comparada com o alvo, em 5.000 sementes. | `python proporcoes.py` |
| `caixas.py` | Refaz o resolvedor dos grupos de caixas da Pressa e conta os estados sem saída. Usa `saida/grupos_caixas.csv`. | `python caixas.py ..\saida\grupos_caixas.csv` |

`taxas.py` reúne as funções de leitura e de cálculo das taxas usadas pelos outros scripts.

## Ordem para reproduzir os resultados

1. Na Godot: `verificar_invariantes.gd`, os scripts de `construtores/` e os de `seletor/`.
2. Em Python: os scripts acima, depois de `exporta_seletor.gd` e `lote_caixas.gd`, que gravam os arquivos usados por
   `seletor.py` e `caixas.py`.
