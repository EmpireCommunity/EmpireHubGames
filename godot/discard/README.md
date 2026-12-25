# Duno - Last Card

A mesa usa o carvalho, o papel, as sombras e os blocos da camada compartilhada em `shared/wood`. O baralho de Duno é desenhado em `wood_cards.gd`. A faixa e o símbolo da cor ficam visíveis mesmo quando as cartas da mão se sobrepõem. Quando parte da mão pode jogar, essas cartas ficam mais altas e ganham uma sombra comprida.

`discard_table.gd` desenha as mensagens da ponte e oferece as intenções legais. `hand_layout.gd` organiza a mão em até três fileiras. As regras continuam em `games/discard/rules/`.

O monte distribui as cartas viradas, e a mão só recebe os controles depois que as faces aparecem. A compra vem do monte, e o descarte cai sobre a pilha. O curinga abre os quatro blocos de cor, cada um com seu símbolo e nome. O aviso de última carta fica no espaço reservado para os bilhetes, com o monte e o descarte à vista.

No fim, a mesa revela as mãos e diz o resultado uma vez no papel compartilhado. Ao girar a tela, a mesa recoloca as cartas e o papel acompanha a nova posição. Com movimento reduzido, a mão e os controles chegam ao estado final de imediato.
