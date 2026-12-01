# Trilha pedagógica — BranchSkipper

> Este documento define **o que** o jogo ensina, **em que ordem** e **com que apoio**. Ele manda sobre a sequência de
> fases: quando houver conflito com `PLANO_DAS_FASES.md`, vale o que está aqui. A história (`HISTORIA.md`) se adapta à
> trilha, e não o contrário.

## Sumário

1. [O problema que esta trilha resolve](#1-o-problema-que-esta-trilha-resolve)
2. [Princípios](#2-princípios)
3. [Conteúdos: conceitos-limiar e comandos](#3-conteúdos-conceitos-limiar-e-comandos)
4. [A sequência](#4-a-sequência)
5. [Anatomia de uma fase tutorial](#5-anatomia-de-uma-fase-tutorial)
6. [Anatomia de uma fase elevada](#6-anatomia-de-uma-fase-elevada)
7. [Auxílios pedagógicos](#7-auxílios-pedagógicos)
8. [Objetivos de aprendizagem por fase](#8-objetivos-de-aprendizagem-por-fase)
9. [Avaliação e telemetria](#9-avaliação-e-telemetria)
10. [O que ficou de fora, e por quê](#10-o-que-ficou-de-fora-e-por-quê)
11. [Onde está no código](#11-onde-está-no-código)

---

## 1. O problema que esta trilha resolve

Na versão anterior o conteúdo ficava "jogado no peito do aluno":

- **O modelo mental chegava tarde.** As três áreas (pasta, staging, histórico) só ficavam visíveis na Fase 3, depois
  de o aluno já ter usado `add` e `commit` duas fases seguidas sem enxergar a staging.
- **Fases densas demais.** A Ponte apresentava `log`, `branch`, `switch` e `merge` de uma vez; o Ponto de Retorno,
  `revert`, `stash` e `reset` (três comandos de natureza e risco diferentes).
- **Uma elevada só, sem retomada.** O que se aprendia nas Fases 3, 5 e 6 nunca era cobrado de novo.
- **Andaime que não se retira.** O comando era liberado um por vez e o resto era recusado: o aluno nunca precisava
  *escolher* o comando, que é a habilidade real. As dicas em níveis existiam só na Fase 4.
- **Carga concorrente.** Combate, inventário, notas e duas vozes falando ao mesmo tempo em que um conceito novo chegava.

## 2. Princípios

1. **Um conceito-limiar por fase.** Cada fase existe para destravar uma ideia (não uma lista de comandos).
2. **Mostro → fazemos juntos → você faz.** Toda fase tutorial termina com uma etapa sem passo a passo.
3. **O estado sempre visível.** O aluno vê, em toda fase, o que está na pasta, na caixa e no histórico.
4. **Escolher o comando é a habilidade.** Nas etapas "você faz" e nas elevadas, todos os comandos já aprendidos ficam
   liberados.
5. **Ajuda sob demanda, em níveis.** Primeiro o objetivo, depois o conceito, por último o comando exato.
6. **Prever antes de executar.** Nos momentos-chave a IA pergunta o que vai acontecer antes de o aluno rodar o comando.
7. **Uma voz ensina.** A IA instrui; o Eidolon é narrativa (opinião, conflito, história), nunca instrução.
8. **Do jogo para o Git real.** A metáfora some aos poucos e cada fase fecha dizendo quando usar aquilo num projeto.
9. **Errar é seguro e barato.** Toda armadilha tem rede de segurança; reiniciar volta a fase ao começo.

## 3. Conteúdos: conceitos-limiar e comandos

| # | Conceito-limiar | Comandos | Por que é limiar |
|---|---|---|---|
| A | **Três áreas e o commit como foto** | `init` `status` `add` `commit` `log` | Sem ele, `add` vira ritual e `commit` vira "salvar". |
| B | **Mudança vs. registro** | `diff` `restore` `restore --staged` | O aluno passa a ver diferença entre o que *está* e o que *foi registrado*. |
| C | **Branch é um ponteiro; HEAD é onde você está** | `branch` `switch` `merge` (fast-forward) | Desfaz a ideia de "branch = pasta copiada". |
| D | **Histórias que divergem e convergem** | `merge` de três vias | O commit de merge com dois pais. |
| E | **Conflito é uma decisão, não um erro** | `merge` com conflito, `merge --abort` | Tira o medo do conflito. |
| F | **Desfazer sem apagar** | `revert` `stash` `stash pop` | Separa "corrigir a história" de "guardar para depois". |
| G | **Desfazer apagando, e a rede de segurança** | `reset --soft/--hard` `reflog` | Mostra o custo do `--hard` e que o Git quase nunca perde nada. |

## 4. A sequência

Oito fases em três atos. **T** = tutorial, **E** = elevada.

| # | Fase | Tipo | Conceito | Comandos novos | Retoma |
|---|---|---|---|---|---|
| 1 | **Sala de Triagem** | T | A | `init` `status` `add` `commit` `log` | — |
| 2 | **O Mural Corrompido** | T | B | `diff` `restore` `restore --staged` | A |
| 3 | **A Ponte Quebrada** | T | C | `branch` `switch` `merge` | A, B (`log`) |
| 4 | **Ecos de Possibilidades** | **E** | D | — (merge de três vias aparece sozinho) | A, B, C |
| 5 | **Linhas Cruzadas** | T | E | `merge --abort` (e o conflito) | A, B, C, D |
| 6 | **Ponto de Retorno** | T | F | `revert` `stash` | A, C |
| 7 | **A Câmara do Reset** | T | G | `reset` `reflog` | A, F |
| 8 | **O Apagador** *(planejada)* | **E** | todos | — | todos |

**Por que esta ordem.**

- **Ato I (Fases 1 a 3): uma linha só, depois a primeira ramificação.** O aluno aprofunda as três áreas numa linha
  única (registrar → comparar → desfazer o que não foi registrado) antes de ramificar. O `log` entra no fim da Fase 1,
  como "olhe a sua obra", e é retomado na Ponte para mostrar o HEAD.
- **Ato II (Fases 4 e 5): divergir e convergir.** A elevada vem logo depois do primeiro merge (fast-forward) e
  mostra o merge de três vias. Só depois vem o conflito, quando a ideia de convergência já está firme.
- **Ato III (Fases 6 a 8): voltar atrás.** Do mais seguro para o mais perigoso: `revert` e `stash` não apagam nada;
  `reset --hard` apaga, e por isso chega junto com o `reflog`, a rede de segurança. A elevada final cobra tudo.

**Mudanças em relação à versão anterior.**

| Antes | Agora | Motivo |
|---|---|---|
| Ponte = Fase 2, Mural = Fase 3 | Mural = Fase 2, Ponte = Fase 3 | Aprofundar as três áreas antes de ramificar. |
| `log` apresentado na Ponte | `log` no fim da Fase 1 | Tira peso da Ponte; o `log` reforça o commit como foto. |
| Fase 6 com `revert`, `stash` e `reset` | Fase 6 (`revert`, `stash`) + Fase 7 (`reset`, `reflog`) | Três comandos de risco diferente numa fase só. |
| `reflog` e `cherry-pick` na Fase 7 | `reflog` na Fase 7; `cherry-pick` fora | O `reflog` é a rede do `reset`; `cherry-pick` não é limiar. |
| `rebase` na Fase 8 | fora | Conceito novo no chefe final vai contra a trilha. |

## 5. Anatomia de uma fase tutorial

Toda tutorial segue as mesmas etapas:

1. **Abertura.** A IA situa o problema no mundo.
2. **Mostro.** A IA apresenta o comando novo. Antes do primeiro uso de um comando-chave, ela **pergunta o que o
   aluno acha que vai acontecer** (previsão, com retorno imediato). O mundo reage e a IA explica o resultado.
3. **Fazemos juntos.** O aluno repete com orientação: o quadro mostra o próximo passo com o comando.
4. **Você faz.** Os estados que repetem o que o aluno **já conhece** viram "você faz": o quadro mostra só o
   **objetivo** (etiqueta "VOCÊ FAZ: sem passo a passo"), e todos os comandos já conhecidos ficam liberados
   (os das fases anteriores da trilha e os já apresentados nesta). O que a IA ainda vai apresentar continua
   guardado. O comando volta a aparecer se o aluno pedir a dica de nível 3.

Estados "você faz" de cada tutorial:

| Fase | Você faz |
|---|---|
| 1 Triagem | registrar os arquivos que faltam, depois do primeiro commit |
| 2 Mural | olhar o estado no início (`status`); descartar a runa corrompida; preparar a aurora |
| 3 Ponte | ler o histórico (`log`); coletar, registrar a peça na branch; voltar para a main |
| 5 Conflito | olhar o estado (`status`); marcar como resolvido (`add`) e fechar o merge (`commit`) |
| 6 Retorno | ler o histórico (`log`); recuperar o trabalho guardado (`stash pop`) |
| 7 Reset | recolocar e registrar a planta (`add`, `commit`); recuperar o mapa com o que o reflog mostrou |

Ao final, o **cartão da fase** resume: o que você fez, os comandos, e quando usar isso num projeto de verdade.

## 6. Anatomia de uma fase elevada

- **Nenhum comando novo.** Os comandos já aprendidos ficam liberados desde o início.
- **O objetivo é dado como meta**, nunca como passos ("as duas realidades precisam coexistir").
- **Ajuda só sob demanda**, em níveis (na Fase 4, as dicas do Eidolon: orientação, conceito, prática).
- **O jogo verifica o *estado* do repositório**, não a sequência de comandos.
- **Travas só contra becos sem saída.** Na Fase 4 o `merge` espera as duas linhas divergirem: antes disso ele faria
  um fast-forward e a fase ficaria sem como divergir de novo.
- **Uma voz ensina.** Na Fase 4 a IA está ausente e o Eidolon é a única voz que orienta; nas tutoriais a IA ensina e
  o Eidolon só comenta.

## 7. Auxílios pedagógicos

| Auxílio | O que é | Onde |
|---|---|---|
| **Painel do repositório** | Pasta, caixa (staging) e histórico, com a branch e o HEAD, atualizados a cada comando. Recolhível (aba `REPO`, tecla `R`). No Mural e no Conflito mostra o modelo da fase. | Todas as fases |
| **Dicas em três níveis** | 1 = objetivo (sempre à vista no quadro), 2 = conceito, 3 = o comando exato. Pedidas com `H`, pelo botão do quadro ou com `git help`; sobem sozinhas a partir do 2º erro seguido. Depois de 60 s parado, a IA lembra que dá para pedir dica. | Todas as tutoriais |
| **Previsão** | "Antes de rodar: o que vai acontecer?" Múltipla escolha (teclas 1 a 3), com retorno e explicação. | Fases 1, 2, 3, 5, 6 e 7 |
| **Metáfora que se retira** | Fases 1 a 5: a metáfora vem junto do termo ("caixa (staging area)"). A partir da Fase 6, a IA diz só "staging area". | Tudo o que a IA diz |
| **Cartão da fase** | O que você fez / comandos / "No Git de verdade". | Tela de vitória |
| **Glossário** | Termo do Git, metáfora do jogo e uma frase de definição. | Menu de pausa (Esc) |
| **Erros explicados** | Cada falha típica tem explicação própria. | Terminal (já existia) |

## 8. Objetivos de aprendizagem por fase

Verbos da taxonomia de Bloom revisada. Cada objetivo é observável no jogo (e na telemetria).

| Fase | Ao final, o aluno… |
|---|---|
| 1 | **descreve** as três áreas; **executa** o ciclo `add` → `commit`; **interpreta** a saída de `status` e `log`. |
| 2 | **compara** a versão atual com a registrada (`diff`); **decide** o que descartar e o que manter; **distingue** `restore` de `restore --staged`. |
| 3 | **explica** a branch como ponteiro e o HEAD; **cria**, **troca** e **integra** uma branch com fast-forward. |
| 4 | **planeja** e **executa** um trabalho em duas branches que divergem; **reconhece** o commit de merge com dois pais. |
| 5 | **interpreta** os marcadores de conflito; **resolve** um conflito escolhendo uma versão ou combinando as duas; **aborta** um merge com segurança. |
| 6 | **desfaz** um commit sem apagar a história (`revert`); **guarda** e **recupera** trabalho em andamento (`stash`). |
| 7 | **distingue** `reset --soft` de `--hard`; **recupera** um commit descartado com o `reflog`; **justifica** quando usar `revert` ou `reset`. |
| 8 | **escolhe** e **combina** os comandos certos para cada situação, sem guia. |

## 9. Avaliação e telemetria

O autoload `Telemetria` grava um `.json` por sessão em `user://telemetria/` (nada é enviado pela rede). Cada evento
tem o tempo desde o início da sessão e a fase. Eventos registrados:

| Evento | Dados |
|---|---|
| `fase_iniciada` / `fase_concluida` | fase, duração |
| `comando` | texto digitado, comando, sucesso, motivo da falha |
| `dica` | nível (1 a 3), gatilho (`erro`, `tempo`, `pedido`) |
| `previsao` | pergunta, alternativa escolhida, se acertou |
| `etapa` | etapa pedagógica alcançada (`mostro`, `juntos`, `voce_faz`, `concluida`) |
| `morte` / `reinicio` | fase |

Também: `sugestao_dica` (a IA lembrou que dá para pedir dica) e `glossario` (o aluno abriu o glossário).

Onde achar os arquivos: no Linux, `~/.local/share/godot/app_userdata/BranchSkipper/telemetria/`. Cenas de teste não
gravam nada; para desligar a gravação, `Telemetria.ativa = false`.

**Sugestão de estudo:** pré-teste conceitual curto, jogo completo, pós-teste com as mesmas questões e uma tarefa no
Git real (transferência). A telemetria mostra onde cada aluno travou e quantas dicas usou.

## 10. O que ficou de fora, e por quê

- **`rebase` e `cherry-pick`:** não são conceitos-limiar e aumentariam a carga no fim. O `GameState` mantém a API do
  `cherry-pick` para uso futuro.
- **Remoto (`clone`, `push`, `pull`):** exige um modelo novo. O cartão final aponta isso como "o próximo passo".
- **`commit --amend`, `tag`:** bons candidatos a conteúdo extra, fora da trilha principal.

## 11. Onde está no código

| O quê | Onde |
|---|---|
| Ordem das fases e comandos que cada uma apresenta | `00_Globals/global_fase_manager.gd` (`FASES`, `COMANDOS_APRESENTADOS`) |
| Você faz, dicas, previsão, tempo parado, metáfora | `Dialogo/Fase1/tutora_fase_1.gd` (base de todas as tutoras) |
| Dados por fase (estados você faz, objetivos, conceitos, previsões) | `_estados_voce_faz()`, `_objetivo()`, `_conceito_da_etapa()`, `_previsoes()` em cada `tutora_*.gd` |
| Quadro da IA (cena) | `Dialogo/Tutora/tutora.tscn` |
| Painel do repositório (cena) | `GeneralNodes/PainelRepositorio/` |
| Pergunta de previsão (cena) | `GeneralNodes/Previsao/` |
| Glossário | `GeneralNodes/PauseMenu/pause_menu.tscn` (`PainelGlossario`) |
| Cartão da fase | `GeneralNodes/VictoryScreen/victory_screen.gd` (`CARTOES`, pela cena) |
| Telemetria | `00_Globals/telemetria.gd` (autoload) |
| Fases 6 e 7 (mesmo cenário) | `fases/retorno/` com o export `variante` (`retorno` ou `reset`); cena da 7 em `fases/reset/` |
| Testes | `test/trilha_auxilios_test.tscn`, `test/reset_fluxo_test.tscn`, `test/fluxo_fases_test.tscn` |
| Conferência visual | `tools/capturar_trilha.tscn` (grava prints dos auxílios) |
