extends Node

## Controla apenas a progressao entre fases.
## O estado do Git de cada fase continua sob responsabilidade do GameState.

## Lista ordenada de fases (a trilha pedagógica: docs/TRILHA_PEDAGOGICA.md). O índice 0 é a Fase 1.
## As pastas têm nomes, não números: para reordenar a trilha, basta mexer aqui.
const FASES: Array[String] = [
	"res://fases/triagem/triagem.tscn",    # Fase 1 (T): init, status, add, commit, log
	"res://fases/mural/mural.tscn",        # Fase 2 (T): diff, restore, restore --staged
	"res://fases/ponte/ponte.tscn",        # Fase 3 (T): branch, switch, merge (fast-forward)
	"res://fases/ecos/ecos.tscn",          # Fase 4 (E): divergir e convergir (merge de três vias)
	"res://fases/conflito/conflito.tscn",  # Fase 5 (T): merge com conflito, merge --abort
	"res://fases/retorno/retorno.tscn",    # Fase 6 (T): revert, stash
	"res://fases/reset/reset.tscn",        # Fase 7 (T): reset --soft/--hard, reflog
]

## Indice da fase atual dentro de FASES (0 = Fase 1).
## Comandos que cada fase APRESENTA (mesma ordem de FASES). Um comando apresentado numa fase é
## "conhecido" em todas as seguintes: nas etapas "você faz" ele fica liberado (escolher é a habilidade).
const COMANDOS_APRESENTADOS: Array = [
	["init", "status", "add", "commit", "log"],
	["diff", "restore"],
	["branch", "switch", "merge"],
	[],
	[],
	["revert", "stash"],
	["reset", "reflog"],
]

var current_level_index: int = 0

## Caminho da cena da fase atual.
func get_current_phase() -> String:
	return FASES[current_level_index]

## Numero da fase atual para exibicao (Fase 1 = 1).
func get_current_phase_number() -> int:
	return current_level_index + 1

## Comandos apresentados nas fases ANTERIORES à cena atual (pela cena, não pelo índice guardado).
func comandos_conhecidos_antes() -> Array[String]:
	var cena := get_tree().current_scene
	var indice := FASES.find(cena.scene_file_path) if cena else -1
	var conhecidos: Array[String] = []
	for i in range(maxi(indice, 0)):
		for comando in COMANDOS_APRESENTADOS[i]:
			conhecidos.append(str(comando))
	return conhecidos

## Existe uma fase depois da atual?
func has_next_phase() -> bool:
	return current_level_index + 1 < FASES.size()

## Caminho da proxima fase, ou "" se nao existir.
func get_next_phase() -> String:
	if not has_next_phase():
		return ""
	return FASES[current_level_index + 1]

## Avanca para a proxima fase, se existir. Retorna false quando nao ha proxima.
func advance_to_next_phase() -> bool:
	if not has_next_phase():
		return false
	current_level_index += 1
	get_tree().paused = false
	get_tree().change_scene_to_file(FASES[current_level_index])
	return true

## Alinha o índice com a cena que está rodando. Serve para quando uma fase é aberta direto
## (editor/F6) em vez de chegar pela sequência: a tela de vitória e o "próximo" passam a valer
## para ela. Cenas fora da lista (testes, ferramentas) não mudam nada.
func sincronizar_com_cena_atual() -> void:
	var cena := get_tree().current_scene
	if cena == null:
		return
	var indice := FASES.find(cena.scene_file_path)
	if indice >= 0:
		current_level_index = indice

## Recomeça a fase atual do zero (menu de pausa e tela de derrota): o Git, o inventário e o progresso
## voltam ao que eram ao entrar nela, e as notas lidas nesta tentativa voltam a aparecer não lidas.
func reiniciar_fase_atual() -> void:
	Telemetria.registrar("reinicio")
	GameState.restaurar_checkpoint()
	Diario.descartar_tentativa()
	get_tree().paused = false
	get_tree().reload_current_scene()

## A fase atual é a última da sequência?
func is_last_phase() -> bool:
	return current_level_index == FASES.size() - 1

## Chamado quando o jogador conclui a fase (botão da tela de vitória): limpa o estado temporário
## (o repositório é preservado) e entra na entrada da fase seguinte. Devolve false se não há
## próxima fase ou se a cena atual não faz parte da sequência.
func concluir_fase_e_avancar() -> bool:
	var cena := get_tree().current_scene
	if cena != null and FASES.find(cena.scene_file_path) < 0:
		return false
	sincronizar_com_cena_atual()
	Diario.confirmar_tentativa()  # as notas lidas nesta fase ficam marcadas para sempre
	if not has_next_phase():
		return false
	GameState.reset_fase()
	return advance_to_next_phase()
