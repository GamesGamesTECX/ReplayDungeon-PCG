# ReplayDungeon PCG

Este repositório reúne o jogo *ReplayDungeon* com o gerador procedural de seções desenvolvido no trabalho de conclusão
de curso *Geração Procedural de Cenários e Heurísticas de Balanceamento de Dificuldade em Jogos Endless Runner*
(Henrique Colares Versiani, UFPel, 2026), junto com os scripts usados para testar o gerador e analisar os resultados.

No *ReplayDungeon*, o personagem avança por uma grade, uma célula por vez, e o mapa não tem fim: novas seções são
acrescentadas à frente do jogador enquanto ele joga. Cada seção pertence a uma de sete categorias (Transição,
Recompensa, Escolha, Bifurcação, Atraso, Pressa e Risco), e cada categoria tem um papel no ritmo da partida, como dar um
respiro ou pôr o jogador em perigo. Em vez de sortear seções prontas, o gerador cria cada uma no momento em que ela é
pedida. Primeiro, o seletor decide a categoria, seguindo uma curva de tensão que aumenta a parcela de seções difíceis ao
longo da partida. Depois, o construtor daquela categoria desenha um caminho da entrada até a saída e só então distribui
os perigos e os objetos em volta dele. Tudo parte de uma semente: repetir a semente repete o mapa.

## Estrutura

```
ReplayDungeon/                              projeto Godot com o jogo completo
  SectionSelector.gd                        seletor de categorias e curva de tensão
  scenes/ProceduralLevelGenerator/          gerador de seções
    SectionFactory.gd                       escolhe o construtor da categoria pedida
    BaseSection.gd                          etapas comuns a todos os construtores e finalização da seção
    TransicaoSection.gd                     construtor da Transição
    RecompesaSection.gd                     construtor da Recompensa
    EscolhaSection.gd                       construtor da Escolha
    BifurcacaoSection.gd                    construtor da Bifurcação
    AtrasoSection.gd                        construtor do Atraso
    RushSection.gd                          construtor da Pressa (Rush era o nome anterior da categoria)
    RiscoSection.gd                         construtor do Risco
  environment/grid/maps/GridMapManager.gd   pede uma nova seção ao gerador sempre que o jogador se aproxima do fim do mapa
Godot PCG Tests/                            testes e análises do gerador
  verificador/                              verificação das invariantes em lote de sementes
  construtores/                             estatísticas de cada construtor
  seletor/                                  sequências e estado do seletor
  tempo/                                    cena que mede o tempo de geração
  python/                                   análises das partidas do evento e simulação da dificuldade
  dados/, saida/                            entrada das análises e arquivos gerados pelos testes
  requirements.txt                          bibliotecas usadas pelos scripts em Python
```

O `README.md` de `Godot PCG Tests/` descreve cada script e a ordem para reproduzir os números da monografia.

## Requisitos

- Godot Engine 4.2.2. Os testes também rodam na 4.3.
- Python 3.10 ou mais recente.
- Para medir o tempo de geração no celular, os *templates* de exportação para Android da mesma versão da Godot.

Os exemplos de comando foram escritos para o PowerShell.

## Jogar com mapas gerados

Abra `ReplayDungeon/project.godot` na Godot e rode a cena `core/main/Main.tscn`. Nas opções do menu, o botão *Mapas*
troca as seções criadas à mão pelas geradas. Com os mapas gerados, aparecem um campo para digitar a semente e a opção de
semente aleatória. A cena `core/main/main_event.tscn` é a versão levada ao evento Rua da Ciência, com o modo de pesquisa
e o modo livre.

## Preparar o Python

Dentro de `Godot PCG Tests/`:

```powershell
py -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
```

## Rodar os testes na Godot

Os scripts de teste ficam fora do projeto, mas usam as classes do próprio jogo. Por isso, a Godot é chamada com o
projeto `ReplayDungeon/` aberto e recebe o caminho completo do script. Na raiz do repositório:

```powershell
$godot = "C:\Programas\Godot\Godot_v4.2.2-stable_win64_console.exe"
$testes = (Resolve-Path "Godot PCG Tests").Path -replace '\\', '/'
& $godot --headless --path ReplayDungeon --editor --quit
```

A terceira linha só é necessária na primeira vez: ela importa o projeto e registra as classes do jogo. Use o executável
que termina em `_console.exe`, que mostra no terminal o que o script imprime.

## Verificar as seções geradas

```powershell
& $godot --headless --path ReplayDungeon --script "$testes/verificador/verificar_invariantes.gd" -- --sementes=1000
```

O verificador gera 1.000 partidas de 40 seções com o código do jogo e confere, em cada seção, as invariantes I1 a I7: se
há um caminho de chão da entrada até a saída, se algum caminho desvia de todos os perigos permanentes, se o caminho
principal está livre deles, se a junção com a seção seguinte está alinhada, se as regras da categoria foram cumpridas,
se a mesma semente gera a mesma seção e se o reparo de contingência foi acionado. Também confere as regras de ritmo do
seletor. A contagem de falhas aparece no terminal, e a situação de cada seção vai para
`Godot PCG Tests/saida/invariantes_por_secao.csv`.

## Estatísticas dos construtores e do seletor

Os scripts de `construtores/` e `seletor/` rodam da mesma forma, trocando o caminho do script. Por exemplo, para ver
quantas serras e quantas tentativas do caminho-cobra aparecem nas seções de Atraso:

```powershell
& $godot --headless --path ReplayDungeon --script "$testes/construtores/atraso_stats.gd"
```

## Medir o tempo de geração

A cena de medição precisa estar dentro do projeto para abrir no editor ou entrar no APK. Copie a pasta
`Godot PCG Tests/tempo` para `ReplayDungeon/testes/tempo`, abra `MedirTempo.tscn` e rode com F6, ou exporte o projeto
com ela como cena principal para medir no celular. A tela mostra a média, a mediana, os percentis 95 e 99 e a seção mais
lenta de cada categoria, entre outras medidas do tempo de construção de uma seção. A pasta `ReplayDungeon/testes/` está
no `.gitignore`, para que a cópia não suba junto com o jogo.

## Analisar as partidas do evento

Dentro de `Godot PCG Tests/python/`, com os dados do evento em `Godot PCG Tests/dados/`:

```powershell
..\.venv\Scripts\python.exe evento_resumo.py
..\.venv\Scripts\python.exe evento.py ..\dados\todas_as_mortes.csv ..\dados\mapa_141257.txt
..\.venv\Scripts\python.exe progressao_dificuldade.py ..\dados\todas_as_mortes.csv --saida ..\saida\progressao
```

Esses scripts calculam a taxa de morte por categoria e por faixa de tensão no mapa jogado no evento e, a partir dela, a
taxa de morte prevista ao longo de uma partida com o seletor atual.

## Dados fora do repositório

Os registros de morte coletados na Rua da Ciência não foram publicados. Sem eles, continuam funcionando todos os testes
na Godot, o `proporcoes.py` e o `caixas.py`. Os demais scripts em Python procuram em `Godot PCG Tests/dados/` o arquivo
de mortes (`todas_as_mortes.csv`) e a lista de categorias do mapa gerado jogado no evento (`mapa_141257.txt`).

## Licença

O código-fonte é distribuído sob a licença MIT, descrita em `LICENSE`. Os recursos de terceiros incluídos no jogo
(modelos, texturas, fontes, sons e o shader da barra de habilidade) mantêm as licenças dos seus autores, listadas em
`CREDITOS.md`.
