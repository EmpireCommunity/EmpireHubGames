# Como criar um jogo

> **Vem mudança por aí.** A parte da mesa deste guia vai mudar com a engine pública planejada; as regras continuam como estão. Leia [O que vai mudar](https://github.com/EmpireCommunity/EmpireHubGamesDevelopment/blob/main/docs/o-que-vai-mudar.md), no guia de quem cria jogos.

Um jogo são duas peças: as **regras**, em TypeScript, que rodam só no servidor, e a **mesa**, uma cena Godot que desenha o que o servidor manda e devolve a jogada. A mesa não decide nada. O contrato entre elas está em `docs/specs/002-playable-activity/contracts.md` do EmpireHub (seções 3 e 8). Use a dama (`games/checkers/rules/` e `godot/checkers`) como exemplo: é o menor jogo completo.

Um jogo novo muda o contrato do Hub (`GameId` é uma lista fechada). Combine antes com quem cuida dele.

## 0. A ficha: `games/<jogo>/game.ini`

Nome, modos, como jogar, capa e licença vão em `games/<jogo>/game.ini`, com `cover.webp` ao lado. O formato e o programa que confere a pasta estão em [`tools/manifest`](../tools/manifest/README.md); os oito jogos da casa servem de exemplo.

## 1. Regras: `games/<jogo>/rules/`

- Copie `package.json` e `tsconfig.json` de `games/checkers/rules/` (pacote `@empirehub/rules-<jogo>`).
- `src/index.ts` exporta `rules`, um `GameRules` de `@empirehub/shared-types`: `modes`, `init`, `apply`, `legalIntents`, `publicView`, `seatView`, `toAct`, `timeout`, `forfeit`, `result` e, se os outros devem ver a jogada sendo preparada, `preview`.
- `init` recebe `mode`, `seats` e, numa série, `first`: o lugar que abre a partida. Sem `first`, a regra escolhe; um `first` que não está em `seats` é um erro, como uma lista de lugares ruim.
- `apply` recebe a intenção crua do cliente: valide tudo antes de usar.
- `publicView` é o que um observador pode ver. O segredo de um lugar (a mão, por exemplo) sai só por `seatView`.
- Sorteio vem de `ctx.randomInt`, nunca de `Math.random`, para os testes repetirem a partida.
- Testes em `src/rules.test.ts`. Rodam aqui mesmo (`pnpm install --ignore-scripts` e `pnpm test`, na raiz). Lint e tipos ainda só rodam a partir de `source/` do EmpireHub, com este repositório em `apps/EmpireGames`: os tipos vêm de `@empirehub/shared-types`, que mora lá.

## 2. Mesa: `godot/<jogo>/`

- `<jogo>.tscn` com a raiz `Node2D` e um script que estende `res://shared/game_table.gd`. Chame `super()` no `_ready`.
- A ponte (`contracts.md` seção 8) traz `load`, `table`, `update`, `preview`, `result` e `settings`; a mesa responde `intent` e `preview`. O `ready`, o `animated` e o `error` saem da ponte e da base; a cena só emite `failed`.
- O carregador entrega `table`, `update` e `result` a `take()` (`shared/game_table.gd`), que segura o que chega enquanto a jogada anterior ainda está na tela. A mesa diz quanto ela dura em `_settle_after`; quem anima por fora disso sobrescreve `_still_shows()`.
- `model.gd`: lê `view`, `events` e `secret` e devolve `{}` quando algo está malformado. Funções puras, fáceis de testar.
- Na cena, implemente:

| Função | Para quê |
|---|---|
| `_design_size()` | Área segura da composição; `_wide` diz se é a larga ou a alta |
| `_set_visible_area(area)` | O fundo até a borda do canvas |
| `_refresh(animate)` | Reposicionar tudo |
| `apply_update(message)` | Guardar `_seq`, a view e `_legal`; `_pending = false`; `_settle_round += 1`; terminar com `_settle_after(duração, _seq)`. Se não der para ler, `failed.emit(...)` |
| `_accepts_input()`, `_press_at`, `_drag_to`, `_release_at` | Toque e mouse, já em unidades do desenho |
| `_emit_intent(jogada)` | Enviar a jogada; só se `_can_act()` |
| `_on_rejected()` | Voltar o que foi movido (`_shake`) |

- Texto e painéis: `_text` e `_panel`. Nome de jogador é entrada de usuário: desenhe como texto, nunca BBCode.
- Som: `_sounds.play("nome", atraso)`, com os nomes de `shared/sounds.gd`, e só quando `message["animate"]`. Força e variante (tipo de jogada, direção) vão em `_sounds.play("nome", atraso, forca, "variante")`; gravações próprias entram na tabela como `nome.variante` ou `nome.hard`, sem código.
- O projeto usa `low_processor_mode`: um quadro só é desenhado quando algo muda. Nada pode contar com um quadro por ciclo: anime com `Tween` ou chame `queue_redraw` a cada mudança.
- O que não se mexe (tabuleiro, mesa) vai por `res://baked.gd`, que desenha uma vez numa textura e redesenha quando o tamanho muda.
- Respeite `_reduced` (menos movimento) e teste as duas composições: 390×844 e 844×390 na tela.
- Registre a cena em `SCENES`, no `godot/main.gd`.

## 3. Ver e testar

- Grave mensagens `table`, `update` e `preview` geradas pelas suas regras em `godot/dev/recorded-<jogo>.js` e inclua o script em `godot/dev/index.html`.
- Cubra em `godot/tests/run_tests.gd` as leituras, os layouts e ao menos um `update` inteiro na cena.

```bash
godot --headless --path godot --import
godot --headless --path godot --script res://tests/run_tests.gd
```

A última linha precisa ser `OK`, sem linhas `ERROR:`. O CI também exporta para a web e falha se o `index.pck` passar de 2 MiB ou o download comprimido passar de 12 MiB.

## 4. Imagens e sons

Prefira desenhar em código ou shader. Se precisar de arquivo, traga do EmpireAssets com o `tools/export.py` de lá, só kits CC0 ou OFL (este repositório é público), e registre como em `godot/sounds/` (veja `tools/sounds.sh`).

## 5. No EmpireHub

Depois que o jogo entrar na `main` daqui, o Hub precisa de: o `GameId` e o contrato, a dependência e o registro em `EmpireServer/src/gamesRegistry/registry.ts`, o cartão, a capa e os textos no `EmpireClient`, e o ponteiro do submodule. Um modo só é oferecido quando a mesa o desenha.
