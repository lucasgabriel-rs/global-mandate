# Roadmap pós-governador: objetivo, eventos e tecnologia

Status: aprovado em 2026-12-13. Etapa 1 (eventos) implementada.

## Intenção e porquê
O núcleo de simulação (economia, diplomacia, política, legislação, IA, save) é denso, mas o jogo parece cru:
não há objetivo, os eventos aleatórios estão desligados (`RANDOM_EVENTS := false` em `scripts/sim/events.gd`)
e a tecnologia não existe (só o setor TECH e a "onda tecnológica" de evento). O jogo continua sendo
**principalmente sandbox**: o jogador nunca é obrigado a perseguir uma meta.

## Objetivos
- Dar direção opcional ao jogador sem tirar a liberdade do sandbox.
- Fazer o mundo reagir sozinho (eventos) e criar decisões com custo (dilemas).
- Adicionar uma camada de tecnologia pequena, que mexa na economia e valha para a IA.
- Terminar o jogo: escopo congelado.

## Não-objetivos
- Árvore de pesquisa completa; combate por unidade; cenários roteirizados; governador v2/v3 (congelados).

## Anti-objetivos (seria falha mesmo funcionando)
- Metas obrigatórias ou tela de "game over por não cumprir meta" no modo livre.
- Eventos que o jogador não consiga reduzir ou desligar.

## Abordagens consideradas (escolhidas pelo usuário em 2026-12-13)
- Objetivo: escolhida **B** (metas opcionais na tela inicial, modo livre padrão) + resumo de legado no fim do mandato.
  Descartadas: A sozinha (sem direção durante a partida), C (cenários roteirizados, conteúdo caro).
- Tecnologia: escolhida **B** (investimento nacional em P&D). Descartadas: árvore completa (escopo), cortar (jogo fica sem progressão).
- Eventos: ligar a constante com opção de frequência.

## Ordem de trabalho
0. `docs/GDD.md` curto: pilares, loop de uma sessão, fora de escopo. Base: README + specs.
1. **Eventos**: opção "frequência de eventos" (desligado / raro / normal) nas configurações e na tela inicial,
   ligada à tabela DIFFICULTY (`world.gd:25`); calibrar frequências com partidas de teste headless; garantir
   que cada evento gere notícia e que os dilemas (`_player_dilemma`) tenham custo claro.
2. **Metas opcionais**: seletor na tela inicial (livre, ou uma meta); painel de progresso no HUD; avaliação mensal
   a partir de valores que a simulação já calcula; vitória da meta mostra um resumo e permite continuar jogando;
   resumo de legado ao fim do mandato reaproveitando `_final_score` (`world.gd:668`).
3. **Tecnologia**: orçamento de P&D (um controle) que alimenta o setor TECH; poucos patamares que destravam
   capacidades modestas; IA usa a mesma regra; entra no save (`to_dict` / `load_dict`) com compatibilidade.
4. **Limpeza**: remover/usar sinais sem ouvinte (`month_passed`, `player_changed`) e funções mortas;
   excluir `.claude/worktrees/` das buscas; atualizar o spec do governador (status desatualizado).

## Restrições
- Godot 4 + GDScript, solo, PC. Textos novos passam pelas traduções existentes (`TranslationServer`).
- Cada etapa precisa de teste headless em `tests/` e manter `tests/save_compat.gd` passando.
- Mudanças no save devem carregar saves antigos.

## Deixado ao construtor (decisões a tomar no plano de cada etapa)
- Lista concreta de metas e seus limiares; quantos patamares de tecnologia e quais capacidades; frequências finais dos eventos.
- Onde o painel de metas e o controle de P&D ficam no HUD.

## Decisões em 1 linha para o GDD
Sandbox por padrão com metas opcionais; eventos ligáveis por frequência; tecnologia como P&D nacional; governador v2/v3 congelados.
