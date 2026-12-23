# Skills de Godot

Cópia sem alterações de três skills do [hibi/godot-claude-kit](https://github.com/hibi/godot-claude-kit) (MIT,
`LICENSE-godot-claude-kit`), versão 0.3.9, commit `121589b71fa52ae31aa86de3e56da6268cc9518b`.

| Skill | Para quê |
|---|---|
| `godot-run` | roda uma cena sem tela e julga pelo log, não pelo código de saída |
| `godot-headless-harness` | confere se todo script e shader compila; lista os avisos do GDScript |
| `godot-screenshot` | captura uma cena em PNG e compara com uma imagem de referência |

- Defina `GODOT_BIN` com o Godot 4.8-stable (no Windows, o `*_console.exe`, pelo Git Bash).
- Ficaram de fora `godot-ci` (o modelo de workflow baixa o motor sem conferir a soma; o nosso CI confere),
  `godot-multiplayer-harness` e `godot-unit-tests` (não usamos RPC do Godot, GUT nem gdUnit4).
- Para atualizar, leia todos os scripts do novo commit, copie as pastas de novo e troque o commit aqui.
