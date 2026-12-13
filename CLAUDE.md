# Global Mandate — guia para o Claude

Jogo de estratégia/geopolítica em tempo real, **Godot 4.7 + GDScript**, PC, dev solo.
O README.md descreve as mecânicas; leia-o antes de mexer em sistemas de jogo.

## Idioma
- Conversa e comentários: português. Código, nomes de variáveis e funções: inglês.
- Textos de UI vão pelos arquivos de tradução em `locale/` (pt_BR é o fallback, mais en e es). Não deixe string de UI fixa no código sem passar pelo sistema de tradução.

## Estrutura
- `scripts/sim/`: simulação sem UI (economia, política, diplomacia, leis, IA). Classe central: `GameWorld` (`world.gd`).
- `scripts/ui/`: janelas e painéis. A UI lê a simulação; a simulação nunca depende da UI.
- `scenes/`: `main.tscn` é a cena principal.
- `data/`: dados do mundo (JSON/CSV), gerados por `tools/*.mjs` (Node). Não edite à mão arquivos gerados.
- `tests/`: testes headless, um script por sistema.
- `tools/raw/` é ignorado pelo git.

## Comandos
```bash
godot --path .                                   # abrir o jogo
godot --headless --path . -s tests/politics.gd   # rodar um teste (SceneTree, imprime "ok:" / "FALHA:")
godot --headless --import --path .               # reimportar recursos (gera .uid e .import)
```
Cada `tests/*.gd` estende `SceneTree` e usa `_check(cond, what)`. Ao alterar um sistema, rode o teste correspondente (ex.: `sim/politics.gd` → `tests/politics.gd`; testes `ui_*` cobrem a interface). Se o teste não tem saída `FALHA:`, passou.

## Convenções GDScript
- Indentação com tabs, tipagem estática onde possível (`var x := 0`, `func f(a: int) -> void`).
- Todo `.gd` novo tem um `.gd.uid` gerado pela Godot: faça commit dos dois.
- Não edite `.tscn`/`project.godot` à mão se der para usar o editor ou o MCP; se precisar, mantenha o formato exato.
- Simulação diária e mensal: a economia roda no dia 1 de cada mês; guerras, parlamento e IA rodam por dia. Evite trabalho pesado por frame.
- Prefira soluções simples e idiomáticas da Godot (signals, Resources, grupos) a abstrações próprias.

## Como trabalhar
- Aponte bugs, problemas de performance e riscos de escopo que notar. O objetivo do projeto é **terminar** o jogo; questione ideias que aumentem muito o escopo.
- Mudanças em mecânicas: pense em loop principal, game feel, progressão, dificuldade e como o jogador aprende.
- Ao tomar uma decisão de design importante, resuma em 1 linha no fim da resposta para atualizar o GDD.
- Desenvolva em branches `claude/*` e abra PR; não faça push direto na `main`.

## MCP da Godot
O `.mcp.json` registra o servidor `godot` (`@coding-solo/godot-mcp`), que permite abrir o editor, rodar o projeto, ler a saída de debug e criar cenas/nós. Requer Node.js 18+ e a variável `GODOT_PATH` apontando para o executável da Godot. Para validar mudanças, prefira rodar os testes headless; use `run_project` + `get_debug_output` para ver erros de script em tempo de execução.
