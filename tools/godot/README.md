# Mesa Godot de um jogo de fora

Um jogo que não é da casa traz o próprio projeto Godot 4.8 em `games/<id>/godot/`, com a cena indicada em `entry` no
`game.ini`. O exemplo é [`games/game-tabletop-tic_tac_toe-2-2`](../../games/game-tabletop-tic_tac_toe-2-2) (`id = velha`).

```bash
node tools/godot/community.ts check games/game-tabletop-tic_tac_toe-2-2   # confere o projeto
node tools/godot/community.ts build games/game-tabletop-tic_tac_toe-2-2   # gera build/community/game-tabletop-tic_tac_toe-2-2/game-tabletop-tic_tac_toe-2-2.pck (precisa do Godot 4.8)
```

- `bridge/bridge.gd` e `bridge/messages.gd` são nossos: copie de `godot/bridge/` e não altere.
- O pacote tem no máximo 1 MiB e é gerado com o nosso `export_presets.cfg`.
- Entram só arquivos de texto do Godot (`.gd`, `.tscn`, `.tres`, `.gdshader`), imagens, sons e fontes. `addons/`, scripts
  `@tool`, plugins e recursos binários são recusados, assim como o acesso a rede, arquivos e ao navegador. Scripts ficam em
  arquivos `.gd`: cenas e recursos não levam script dentro nem escapes `\u`.
- Nada que o jogo grava em `user://` fica guardado.
