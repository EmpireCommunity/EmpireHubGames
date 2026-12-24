---
name: EmpireHubGames
description: A linguagem visual e sonora das oito mesas do EmpireHub
colors:
  turn: "#FFCC00"
  last-move: "#BFA6F2"
  warning: "#FF8080"
  ink: "#14101C"
  text: "#F4EFFA"
  gold: "#D4AF37"
  gold-soft: "#F0D77A"
---

# Design System: EmpireHubGames

> Versão 1. A paleta, a tipografia, as composições, as peças e os Do's and Don'ts são os do `DESIGN.md` do EmpireHub e
> valem aqui. Este arquivo acrescenta o que se move e o que se ouve. O código é `godot/shared/effects.gd` e
> `godot/shared/sounds.gd`.

## Overview

**Creative North Star: "A mesa sob a lâmpada"**

O hub mostra a mesa vista de cima; os jogos acendem a lâmpada sobre ela. O que acontece na partida acontece com a luz e
com a matéria da mesa: a luz abre em quem venceu, baixa para quem perdeu, e os losangos de latão que já enfeitam as
molduras se soltam na vitória. Nada de confete, clarão em volta de elemento ou clima de cassino.

**Key Characteristics:**
- Um momento, um efeito, um som, iguais nas oito mesas.
- O efeito conta o que aconteceu; quem ganhou também está escrito.
- Parada, a mesa não desenha nenhum quadro.

## A mesa de madeira

> A linguagem escolhida pelo dono em 2026-12-24 para as oito mesas. **O truco já a usa; as outras entram uma a uma e, até
> lá, seguem as seções de baixo.** Onde as duas divergem, numa mesa já trocada vale esta. As imagens, medidas e cores já iluminadas estão
> em `godot/shared/wood/README.md`.

Uma mesa de madeira de verdade, à tarde, perto de uma janela. As cartas, o tabuleiro e as peças estão pousados nela. **Toda
palavra está num papel, toda ação é um bloco pintado, e mais nada existe.**

- **Matéria:** carvalho na mesa, bordo e nogueira nos tabuleiros, papel fosco nas cartas e nos bilhetes, tinta nos blocos.
  Fotografada ou assada da mesma cena; madeira nunca é desenhada por código.
- **Luz:** uma janela, em cima à esquerda. Toda sombra cai para a direita e para baixo: (2, 2) em repouso, (0,65 h, 0,61 h)
  para o que está a `h` unidades da mesa. Sem brilho em volta, sem degradê de enfeite, sem contorno.
- **Tipo:** só Alegreya Sans, 500, 800 e 900, com algarismos alinhados. Tamanhos 17, 22 e 34; a palavra que importa, de 56 a 80.
  O chão de 13 px continua.
- **Cor:** palavras `#241a3d`; violeta `#3d2c7a` na ação principal, no que se pode escolher e na sua vitória; tijolo `#a3231b`
  no aumento; areia `#d3b98d` na saída; laranja `#c5480f` na última jogada do tabuleiro. O amarelo da vez, o dourado e os
  losangos saem.
- **Uma vez só:** a vez e o relógio ficam no papel do seu lado; o nome, no bilhete junto das cartas de cada um.
- **Dois sinais:** a cor nunca vem sozinha. A manilha está escrita e tem estrela; o que se pode escolher tem anel ou contorno.
- **Figuras:** valete, dama e rei são um busto grande, com silhueta e cor próprias, legíveis em cinza na largura da mão.
- **Casa escura e peça escura:** a peça preta é ébano com um fio de luz, e a nogueira das casas é clara o bastante para a
  silhueta aparecer.

**Movimento: peso, nunca efeito.** Sem salto, sem confete, sem luz que se abre.

| Momento | Tempo | Curva |
|---|---|---|
| Distribuir | 360 ms por carta, 100 entre elas; a vira vira aos 0,72 s e a sua mão a 1,0 s, 260 ms cada | desliza: cúbica de saída; vira: cúbica de entrada e saída |
| Captura | a peça tomada sai primeiro e deita na mesa, 620 ms; quem captura pousa em 420, começando 300 depois | cúbica de entrada e saída, um arco |
| Aumento | o bilhete é jogado na mesa, 200 ms | cúbica de saída |
| Mão nova | a vaza é recolhida para o baralho e vira no caminho, 280 ms por carta, 50 entre elas | entrada e saída suaves |
| Fim | ver abaixo | |

**O fim** (`shared/wood/ending.gd`), contado do repouso da última jogada:

| | O que acontece | Repousa em |
|---|---|---|
| Vitória | a peça que decidiu sobe e bate na mesa (0,26 s); as vizinhas são empurradas e a poeira sai da madeira; o papel com as palavras é jogado por cima (0,66 s); o carimbo da coroa é apertado nele (0,90 s) | 1,25 s |
| Derrota | a peça desce sem pancada; o papel desliza do lado de quem venceu (0,82 s); sem poeira e sem carimbo | 0,95 s |
| Empate | as peças se afastam por igual e o papel pousa reto entre elas (0,50 s) | 0,80 s |

- O som do momento toca na batida; o papel e o carimbo têm o seu. A última jogada fica na mesa, por baixo do papel.
- As palavras aparecem uma vez: a placa de quem venceu não as repete.
- Girar o celular no meio não interrompe: tudo sai do tempo decorrido e do lugar dado pela mesa.
- As regras de "How a match ends" valem inteiras. Com movimento reduzido, o último quadro, de uma vez, e só o som do momento. A
  qualidade leve só corta os pixels.

**Do ludo:** discos pintados com o sinal de cada um, não peões: em cinza, a 390 px, as cabeças dos peões se confundiam.

## Colors

- **Amarelo da vez** (`turn`): só para quem deve agir agora. Nunca na vitória nem no ponto.
- **Dourado** (`gold`, `gold-soft`): ponto e vitória. **Violeta claro** (`last-move`): empate e última jogada.
- **Tinta** (`ink`): derrota, e o contorno escuro de toda marca que cai sobre a cor da mesa.

## Typography

A fonte da mesa, engrossada, nunca abaixo de 13px na tela. Palavras do fim: 34 unidades; ponto: 26.

## Layout

As composições são as da tabela "Composições das mesas" do `DESIGN.md` do hub, com uma diferença: o dominó em pé tem 380 de
largura e de 500 a 640 de altura, conforme o espaço.

## Components

### Moments

| Momento | Movimento | Duração | Som | Movimento reduzido |
|---|---|---|---|---|
| Distribuir | Cada carta ou pedra sai do monte até a mão | 240 ms cada, 60 entre elas, até 700 no total | `deal` | Já na mão; um som |
| Jogar, mover | A peça desliza e pousa; o som é no pouso | 220 ms (240 nas cartas) | `card`, `tile`, `piece` | Já no destino |
| Comprar | Do monte para a mão | 240 ms | `draw` | Já na mão |
| Captura `*` | Anel na cor da peça tomada e seis traços para fora | 300 ms | `capture` | Só o anel, parado |
| Ponto `*` | "+3" sobe 28 unidades de onde se pontuou | 800 ms | `points` | "+3" parado |
| Sua vez `*` | Linha amarela abre do meio do seu lado | 600 ms | nenhum: o hub já toca o aviso | Linha inteira, parada |
| Últimos 5 s | O número do relógio pulsa até 112%, uma vez por segundo; só na sua vez | 1 s | `tick` | O número só muda |
| Pedido, aviso | A chamada entra de 2,2 a 1; no truco, a mesa treme | 200 ms | `call` | A chamada aparece, sem tremor |
| Passar | A palavra | 800 ms | `knock` | Igual |
| Jogada recusada | A peça volta e balança 6 unidades | 160 ms | `refused` | Já no lugar |
| Fim da mão | A chamada com o placar | até a próxima distribuição | `round` | Sem entrada |
| Vitória `*` | A luz abre no vencedor, a peça que decidiu salta e pousa, anel dourado, losangos em duas levas, o brasão de latão atrás das palavras | 1,1 s | `win` | Luz, anel e palavras, parados |
| Derrota `*` | A mesa escurece a partir das bordas, e nomes e placar continuam legíveis | 1,1 s | `loss` | Escura, parada |
| Empate `*` | Duas barras iguais abrem do centro para os dois lados | 1,1 s | `tie` | Barras e palavras, paradas |

`*` feito por `effects.gd`, que também toca o som. O resto é da mesa, com `_sounds.play`.
A curva é `cubic-bezier(.16, 1, .3, 1)`: chega rápido e assenta devagar. Trajeto de bola e queda de dado seguem a física.

### How a match ends

1. O efeito começa quando a última jogada parou. A mesa segura `animated` por `delay + LIFE[momento]`. O fim leva 1,2 s de
   alvo e 2 s no máximo, contados do repouso da última jogada, não da chegada da atualização: uma captura dupla ou uma
   caminhada no ludo pode demorar mais.
   Só o dominó passa dos 2 s: segura `animated` por cerca de 2,8 s, para as últimas mãos ficarem 1,5 s à vista antes da
   janela do hub.
2. Quem dispara é o `result`, nunca a `view`: desistência e tempo esgotado não têm evento próprio. Nesses casos `animated`
   já foi enviado, e o efeito cabe no 1,2 s que o hub espera.
3. O momento sai do `outcome` do lugar `_match_seat`: `win`, `loss`, ou `draw`, que é `tie`. Nunca de `_winner_seat()`, que
   é só o primeiro vencedor. Quem assiste vê e ouve a vitória, ou o empate quando ninguém venceu.
4. Um retrato (`animate: false`) mostra o estado final, sem efeito nem som.
5. A próxima atualização interrompe o efeito. Mudar o tamanho da janela não: o fim continua no meio da mesa.

| Para quem | Palavras |
|---|---|
| Venceu | "Você venceu!"; em dupla, "Sua dupla venceu!" |
| Perdeu | "Bia venceu"; em dupla, "A outra dupla venceu"; se outros empataram, "Bia e Caio empataram" |
| Empatou | "Empate" |
| Assiste | "Bia venceu"; em dupla, "Bia e Duda venceram" |

O nome entra já cortado na largura, como em `_winner(34, largura)`: numa frase longa demais, o corte cairia no verbo.
O fim toca um som só: `win`, `loss` ou `tie`, sem `points` junto.

### Light quality

O hub pode pedir `quality: "light"` para um celular fraco. Sem o campo, vale a alta. A troca é na hora.

- **Menos pixels:** no máximo 1,5 do canvas para cada um da página. O texto continua nítido.
- **Efeitos:** a vitória fica sem a luz, sem os losangos e sem o brasão. Anel, palavras, peça que salta e som continuam.

| Quadros por segundo, tela de densidade 3 | Alta | Leve |
|---|---|---|
| Vitória | 12,0 | 40,2 |
| Tacada da sinuca | 7,1 | 18,1 |
| Cartas do Duno | 7,0 | 7,2 |

Medido no Chromium com a CPU 6 vezes mais lenta e gráficos por software, que exageram o custo dos pixels: a GPU de um celular
não sofre tanto. Não verificado em celular de verdade. Limitar a 30 quadros não ajudou e ficou de fora.

### Reduced motion and mute

Nada se desloca, treme nem se repete; as mesmas palavras e marcas aparecem no lugar. O som continua. O mudo cala tudo e
não muda a imagem: nenhuma informação está só no som.

### Keyboard

As setas levam o foco entre o que o servidor oferece, nunca por casa vazia. Enter ou espaço escolhe e confirma; Esc desiste
da escolha. Tab sai do jogo. A sinuca mantém as teclas dela.

- **Marca do foco:** quatro cantoneiras em volta do alvo, traço `text` de 3 sobre `ink` de 6, a 4 unidades dele, com braços de
  um quarto do lado. A forma a separa do anel da vez, do tracejado do destino e do contorno da última jogada; o par claro e
  escuro aparece em casa clara, casa escura, carta e madeira. Nunca em `turn`.
- **Quando aparece:** só depois da primeira tecla. Um toque a esconde. Some quando a vez passa ou nada é oferecido.
- **Movimento:** desliza até o próximo alvo em 120 ms. Com movimento reduzido, salta. Não pisca e não tem som.
- **Palavras,** na pílula de situação, na primeira tecla de cada partida, por 4 s: "Setas escolhem, Enter joga, Esc desiste".
  Com algo já escolhido: "Enter confirma, Esc desiste". No dado do ludo: "Enter joga o dado".

### Shared and own

- **Das oito mesas:** os seis momentos com `*`, os nomes dos sons, a curva.
- **De cada jogo:** o caminho da peça, o dado, a tacada e a chamada do truco. Nenhum jogo tem partícula ou som próprio.

## Do's and Don'ts

### Do:
- **Do** passar em `text` as palavras do fim, exceto onde a mesa já as mostra grandes.
- **Do** chamar `stop()` quando chega uma atualização.
- **Do** abrir a linha da vez logo acima da sua mão ou do seu lado, longe da borda e da faixa dos jogadores.
- **Do** contornar com `ink` a marca que pode cair sobre a própria cor.

### Don't:
- **Don't** tocar som ao começar a vez.
- **Don't** mostrar dois efeitos de fim, nem prender o toque por mais de 400 ms.
- **Don't** desenhar quadros com a mesa parada.
