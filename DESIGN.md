---
name: EmpireHubGames
description: A linguagem visual e sonora das oito mesas do EmpireHub
colors:
  words: "#241A3D"
  soft-words: "#5A4A3A"
  paper: "#FBF9F3"
  choice: "#3D2C7A"
  brick: "#A3231B"
  sand: "#D3B98D"
  on-block: "#F6F0E2"
  last-move: "#C5480F"
  ink: "#14101C"
  text: "#F4EFFA"
typography:
  body:
    fontFamily: "Alegreya Sans"
    fontSize: "17px"
    fontWeight: 800
  title:
    fontFamily: "Alegreya Sans"
    fontSize: "22px"
    fontWeight: 800
  display:
    fontFamily: "Alegreya Sans"
    fontSize: "34px"
    fontWeight: 900
rounded:
  paper: "2px"
  card: "8px"
  block: "9px"
components:
  slip:
    backgroundColor: "{colors.paper}"
    textColor: "{colors.words}"
    rounded: "{rounded.paper}"
  block-main:
    backgroundColor: "{colors.choice}"
    textColor: "{colors.on-block}"
    rounded: "{rounded.block}"
    height: "52px"
  block-raise:
    backgroundColor: "{colors.brick}"
    textColor: "{colors.on-block}"
    rounded: "{rounded.block}"
    height: "52px"
  block-leave:
    backgroundColor: "{colors.sand}"
    textColor: "{colors.words}"
    rounded: "{rounded.block}"
    height: "52px"
---

# Design System: EmpireHubGames

> Versão 2. As oito mesas são de madeira, a linguagem que o dono escolheu em 2026-12-24. As composições das mesas continuam
> sendo as do `DESIGN.md` do EmpireHub. O código comum é `godot/shared/wood/`; as imagens, medidas e cores já iluminadas
> estão no `README.md` de lá e no da pasta de cada jogo. O código ainda chama tudo isto de "A mesa de madeira".

## Overview

**Creative North Star: "A mesa de casa"**

Uma mesa de madeira de verdade, à tarde, perto de uma janela. As cartas, o tabuleiro e as peças estão pousados nela. **Toda
palavra está num papel, toda ação é um bloco pintado, e mais nada existe.** O que acontece na partida acontece com o peso das
coisas: uma peça bate, um papel é jogado, a poeira sai da madeira. Nada de confete, luz que se abre ou clima de cassino.

**Key Characteristics:**
- Matéria, luz e som são os mesmos nas oito mesas.
- O movimento conta o que aconteceu; quem ganhou também está escrito.
- Parada, a mesa não desenha nenhum quadro.

## Colors

As cores são de tinta e de papel, já iluminadas pela janela.

- **Palavras** (`words`): todo texto no papel; `soft-words` para o que é secundário.
- **Violeta** (`choice`): a ação principal, o que se pode escolher, de quem é a vez e a sua vitória.
- **Tijolo** (`brick`): o aumento, o aviso e o carimbo da coroa. **Areia** (`sand`): a saída.
- **Laranja** (`last-move`): só a última jogada.
- **Tinta e claro** (`ink`, `text`): o par da marca do foco do teclado.

**A Regra dos Dois Sinais.** A cor nunca vem sozinha. A manilha está escrita e tem estrela; o que se pode escolher tem anel ou
contorno; cada cor do ludo tem o seu sinal. Nas damas, um lado é claro e o outro escuro, o que se vê também em cinza; no conjunto 1,
o tampo também muda.

## Typography

Só Alegreya Sans, 800 e 900, com algarismos alinhados. Tamanhos 17, 22 e 34; a palavra que importa, de 56 a 80. Nunca abaixo de
13 px na tela, contados na página e não no canvas.

## Layout

As composições são as da tabela "Composições das mesas" do `DESIGN.md` do hub, com uma diferença: o dominó em pé tem 380 de
largura e de 500 a 640 de altura, conforme o espaço, e o deitado tem 510 de altura e de 800 a 1150 de largura.

A vez e o relógio ficam no papel do seu lado; o nome, no bilhete junto das cartas ou das peças de cada um. Cada coisa é dita uma
vez só.

**Capote, mesa aberta.** O que é de cada pessoa (nome, palpite, vazas, vidas, vez e relógio) está nas placas do hub. A mesa tem só
as cartas, o papel da manilha (a vira, o nome dela e a ordem de fraco a forte), o monte e, na hora do palpite, a pergunta com o
relógio sobre os blocos. O meio fica livre; cada carta jogada fica do lado de quem jogou. O papel da manilha fica no canto de cima
à esquerda, embaixo numa janela larga e baixa, e atravessado embaixo no celular; o monte, do outro lado.

**Truco, mesa aberta.** Igual: nomes, pontos, quanto a mão vale, as três vazas, a vez e o relógio estão nas placas do hub. A mesa tem
as cartas, o papel da manilha, o monte e os blocos do truco e da carta coberta; a frase só aparece sobre eles quando se pede algo a
esta pessoa (responder a um aumento, a mão de onze, a mão de ferro, cobrir a carta).

**Duno, mesa aberta.** Nomes, quantas cartas cada um tem e a vez estão nas placas do hub. A mesa tem o monte (a altura segue o
que resta, com o número embaixo), o descarte, a cor em vigor, o sentido, a mão e os blocos; a frase só aparece quando há algo a
fazer além de jogar uma carta. No começo as 108 cartas são embaralhadas e saem uma a uma para todos. Acabado o monte, o
descarte, menos a carta de cima, volta para ele e é embaralhado à vista, com "Embaralhou".

**Dominó, mesa aberta.** Nome, número de pedras, "passou", vez, relógio e os pontos das duplas estão nas placas do hub. A mesa
tem a corrente, que fica com o meio todo, a sua mão, na Compra o monte e o que se pede a você ("Compre do monte", "Sem jogada:
passe" com o bloco "Passar", a pedra que não encaixa). O monte mostra uma pedra por pedra que sobrou, para contar no olho: duas
colunas deitadas ao lado da mesa larga, uma fileira em pé no alto da mesa em pé; vazio, some, e a corrente ganha o lugar. Quem
assiste não vê pedras de ninguém na mão: elas saem e chegam pela borda, na direção da placa.

## Elevation & Depth

Uma janela, em cima à esquerda. Toda sombra cai para a direita e para baixo: (2, 2) em repouso, (0,65 h, 0,61 h) para o que está a
`h` unidades da mesa, que na tela sobe 0,42 h. Sem brilho em volta e sem degradê de enfeite.

**A Regra da Luz Parada.** Uma imagem assada nunca é girada, porque a luz giraria com ela. O que deita tem a sua própria imagem.

## Shapes

- **Matéria:** carvalho na mesa, bordo e nogueira nos tabuleiros, papel fosco nas cartas e nos bilhetes, tinta nos blocos, linho
  azul na sinuca. Fotografada ou assada da mesma cena; madeira nunca é desenhada por código.
- **Figuras:** valete, dama e rei são um busto grande, com silhueta e cor próprias, legíveis em cinza na largura da mão.
- **Casa escura e peça escura:** a peça preta é ébano com um fio de luz, e a nogueira das casas é clara o bastante para a
  silhueta aparecer.

## Components

### Pieces and sets

Três jogos têm conjuntos de peças. Cada pessoa escolhe o seu em Ajustes, e a escolha vale **só na tela dela**: os outros continuam
vendo o que escolheram.

| Jogo | Padrão | Os outros |
|---|---|---|
| Ludo | 2, o peão clássico com o sinal grande na cabeça | 1, disco; 3, peão desenhado; 4, peão alto com a base na forma do sinal; 5, ficha com borda |
| Damas | 1, bordo e nogueira | 2, creme e vermelha; 3, branca e grafite, com coroa dourada |
| Dominó | 2, marfim com pontos fundos | 4, preta com pontos brancos; o verso é o mesmo |

- **Joga-se igual com todos.** Mesma célula, mesmo ponto de apoio e mesma luz. No ludo o sinal é sempre o mesmo:
  quadrado verde, círculo laranja, triângulo vermelho, losango azul.
- **As palavras seguem o conjunto:** o lado escuro das damas é "pretas" no 1, "vermelhas" no 2 e "cinza" no 3.
- **A troca é na hora,** também no meio da partida. Um número desconhecido, ou a falta de escolha, volta ao conjunto de hoje
  (peão 2, dominó 2, dama 1).
- **Só o escolhido é carregado.**

### Moments

Peso, nunca efeito. Tudo desliza e assenta; nada salta.

| Momento | O que se vê | Tempo | Som |
|---|---|---|---|
| Distribuir cartas | Cada carta sai do baralho | 360 ms por carta, 100 entre elas | `deal` |
| Dominó: mão nova | As pedras da mão anterior viram e se juntam no meio; as 28 são mexidas com duas mãos, de face para baixo, e saem uma de cada vez: a sua vira ao pousar, as dos outros saem pela borda em direção à placa, o que sobra vai para o monte (no Bloqueio, é posto de lado e some). Nada é oferecido até as mãos estarem completas. Em Duplas, antes de juntar, as mãos que sobraram ficam 1,75 s à vista sobre a corrente fechada | junta 350 ms; mexer 900 ms; cada pedra voa 300 ms, no máximo 70 entre elas e 800 da primeira à última | `shuffle`, depois um `deal` a cada quatro pedras |
| Jogar carta ou pedra | Desliza e pousa; o som é no pouso | 240 ms a carta, 220 a pedra | `card`, `tile` |
| Mover no xadrez e nas damas | Um arco até a casa | 420 ms por passo; nas damas, 1,2 s no máximo | `piece` |
| Andar no ludo | De casa em casa | 150 ms por casa, 1,2 s no máximo | `piece` |
| Captura | A peça tomada sai primeiro; quem captura começa 300 ms depois. No ludo, ela é erguida e volta para a base | 620 ms | `capture` |
| Dado do ludo | Uma jogada de verdade, gravada de uma simulação: cai, rola sobre as arestas, balança e para na face do servidor | 0,93 s | `dice` |
| Tacada | O taco bate e as bolas seguem a física; a que cai afunda na caçapa | 250 ms e 200 ms | `strike`, `pocket` |
| Aumento | O bilhete é jogado na mesa | 200 ms | `call` |
| Passar | A placa de quem passou diz (hub); a mesa só bate | — | `knock` |
| Mão nova | A vaza volta para o baralho e vira no caminho | 280 ms por carta, 50 entre elas | nenhum; depois, `deal` |
| Capote e truco: mão nova | O monte vem ao meio e as 40 cartas voltam para ele; é cortado e riflado duas vezes; sai uma carta de cada vez para cada pessoa (quem não é você recebe o verso, que sai da mesa em direção à placa), a vira por último; o monte volta ao canto, mais baixo. O papel da manilha fica em branco até a vira mostrar a face | junta o tempo da última carta chegar (280 ms e 50 por carta); riflar 900 ms; cada carta voa 300 ms, no máximo 100 entre elas e 850 da primeira à última | `shuffle.cards`, depois um `deal` por carta |
| Últimos 5 s | O número do relógio pulsa até 112%, uma vez por segundo, só na sua vez | 300 ms | `tick` |
| Jogada recusada | A peça volta e balança | 160 ms | `refused` |

A sua vez não tem efeito nem som na mesa: o papel do seu lado a diz, e o hub já toca o aviso.

### How a match ends

`shared/wood/ending.gd`, contado do repouso da última jogada:

| | O que acontece | Repousa em |
|---|---|---|
| Vitória | a peça que decidiu sobe e bate na mesa (0,26 s); as vizinhas são empurradas e a poeira sai da madeira; o papel com as palavras é jogado por cima (0,66 s); o carimbo da coroa é apertado nele (0,90 s) | 1,25 s |
| Derrota | a peça desce sem pancada; o papel desliza do lado de quem venceu (0,82 s); sem poeira e sem carimbo | 0,95 s |
| Empate | as peças se afastam por igual e, depois da batida, o papel pousa reto entre elas (0,52 s) | 0,80 s |

1. O fim começa quando a última jogada parou, e a mesa segura `animated` até ele repousar: 2 s no máximo, contados desse repouso e
   não da chegada da atualização. Só o dominó passa disso, cerca de 2,8 s, para as últimas mãos ficarem 1,5 s à vista antes da
   janela do hub.
2. Quem dispara é o `result`, nunca a `view`: desistência e tempo esgotado não têm evento próprio.
3. O momento sai do `outcome` do lugar `_match_seat`: `win`, `loss`, ou `draw`, que é `tie`. Nunca de `_winner_seat()`, que
   é só o primeiro vencedor. Quem assiste vê e ouve a vitória, ou o empate quando ninguém venceu.
4. Um retrato (`animate: false`) mostra o estado final, sem efeito nem som.
5. A próxima atualização interrompe o fim. Girar o celular não: o papel volta a pousar no lugar novo.
6. O som do momento toca na batida; o papel e o carimbo têm o seu. A última jogada fica na mesa, por baixo do papel.
7. As palavras aparecem uma vez: a placa de quem venceu não as repete.

| Para quem | Palavras |
|---|---|
| Venceu | "Você venceu!"; em dupla, "Sua dupla venceu!" |
| Perdeu | "Bia venceu"; em dupla, "A outra dupla venceu"; se outros empataram, "Bia e Caio empataram" |
| Empatou | "Empate" |
| Assiste | "Bia venceu"; em dupla, "Bia e Duda venceram" |

O nome entra já cortado na largura: numa frase longa demais, o corte cairia no verbo. Do momento toca um som só, sem `points`
junto.

### Light quality

O hub pode pedir `quality: "light"` para um celular fraco. Sem o campo, vale a alta. A troca é na hora, e só corta os pixels: no
máximo 1,5 do canvas para cada um da página. A mesa, os papéis e o fim são os mesmos, e o texto continua nítido. Não verificado em
celular de verdade.

### Reduced motion and mute

Num jogo o movimento é a informação: o que se moveu, de onde para onde, continua visível. Na Sinuca a tacada rola do golpe até o
repouso, e a branca posta por outra pessoa viaja até o lugar; só sai o que enfeita (tremidas, pulsos, o voo do papel, a mesa que
desliza). No Capote nada voa, mas cada momento fica parado na mesa o tempo de ser lido: a carta jogada, a vaza inteira, a palavra
do fim da mão, quem saiu. A mão nova, a manilha e o monte aparecem de uma vez. Nas outras mesas, por enquanto, aparece o último quadro de uma vez, com as mesmas palavras, marcas e sons.
O mudo cala tudo e não muda a imagem: nenhuma informação está só no som.

### Keyboard

`shared/keyboard.gd`. **O ludo, as damas, o xadrez, o truco, o Duno, a capote e o dominó já usam.** A sinuca mantém as teclas dela.

Esquerda e direita passam por tudo o que o servidor oferece, na ordem de leitura; cima e baixo vão ao mais próximo. Nunca param em
casa vazia. Enter ou espaço escolhe e confirma; Esc desiste da escolha. Tab sai do jogo.

- **Marca do foco:** quatro cantoneiras em volta do alvo, traço `text` de 3 sobre `ink` de 6, a 4 unidades dele, com braços de
  um quarto do lado. A forma a separa do anel violeta do que se pode escolher e da marca laranja da última jogada; o par claro e
  escuro aparece em casa clara, casa escura, carta e madeira. Fica sobre as peças e o dado, e sob as frases da mesa.
- **Quando aparece:** só depois da primeira tecla, que mostra o foco e não confirma nada. Um toque a esconde. Some quando nada é
  oferecido.
- **Movimento:** desliza até o próximo alvo em 120 ms. Com movimento reduzido, muda de lugar na hora. Não pisca e não tem som.
- **Nas cartas:** a ordem é a mão da esquerda para a direita, o monte e os blocos; esquerda e direita seguem essa ordem. Numa mão
  apertada do Duno o foco cerca a parte visível da carta. Enter faz o que o toque faz, com as mesmas confirmações. Depois de a
  oferta mudar, o primeiro Enter só mostra ("Enter de novo confirma"); numa pergunta (truco, mão de onze, cor, palpite) ele só
  responde depois de uma seta ("Escolha com as setas"), e o foco começa no que custa menos: correr, voltar, o menor palpite. As
  palavras vão no lugar da frase do papel.
- **Palavras,** num papel, na primeira tecla de cada partida, por 4 s: "Setas escolhem, Enter joga, Esc desiste". Com uma peça já
  escolhida nas damas: "Enter confirma, Esc desiste". No dado do ludo: "Enter joga o dado". Se a regra obriga a capturar, as
  damas dizem isso, porque o foco pula as outras peças.
- **No dominó:** pedras com jogada, monte, "Passar" e a folha do resultado. Enter é um toque. Escolhida a pedra que encaixa nas
  duas pontas, o foco fica nela e as setas levam às pontas. Se o alvo em foco deixa de ser oferecido, a marca some, e a tecla
  seguinte só mostra onde ela está. O papel das teclas fica acima da mão.

### Shared and own

- **Das oito mesas:** `shared/wood/`, com a madeira, a luz, o papel, os blocos, as sombras e o fim; os nomes dos sons; a marca do foco.
- **De cada jogo:** as peças e os conjuntos, o caminho delas, o dado, a tacada e a chamada do truco.
- **Aposentado:** a linha amarela da vez, a lâmpada, os losangos e o brasão de latão de `shared/effects.gd`. Nenhuma mesa os mostra.

## Do's and Don'ts

### Do:
- **Do** pôr toda palavra num papel e toda ação num bloco.
- **Do** chamar `stop()` no fim quando chega uma atualização, e `place()` quando a mesa muda de tamanho.
- **Do** dar a cada conjunto novo a célula, o apoio e a luz do padrão, e olhá-lo em cinza a 390 px.
- **Do** desenhar todas as sombras primeiro, e depois as peças, da fileira de trás para a da frente.

### Don't:
- **Don't** tocar som ao começar a vez.
- **Don't** usar amarelo da vez, dourado na mesa, brilho em volta ou contorno como enfeite. Só a coroa do
  conjunto 3 das damas é dourada.
- **Don't** mostrar dois fins, nem prender o toque por mais de 400 ms.
- **Don't** desenhar quadros com a mesa parada.
