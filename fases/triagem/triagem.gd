extends Node2D

@onready var exit_area: ExitArea = $ExitArea
@onready var victory_screen: CanvasLayer = $VictoryScreen

var fase_concluida: bool = false

## Arquivos do mapa que precisam estar versionados para liberar a saída
## (lidos dos itens colocados na cena, a mesma fonte usada pela IA e pelos objetivos).
var _arquivos_requeridos: Array[String] = []

# A Fase 1 sempre começa do zero: ao entrar (jogo novo) ou ao reiniciar depois de uma derrota,
# o Git do jogador é esquecido e os itens voltam ao mapa. Sem isso a saída ficaria trancada
# para sempre (ela só abre no evento de commit) e o repositório lembraria de itens "perdidos".
# Em _enter_tree (antes dos filhos): a tutora e o checkpoint já encontram o repositório zerado.
func _enter_tree() -> void:
	GameState.resetar_repositorio()

func _ready() -> void:
	for item in get_tree().get_nodes_in_group(ItemColetavel.GRUPO_ARQUIVOS):
		_arquivos_requeridos.append(item.nome_do_item)

	GameState.commit_realizado.connect(_on_commit_realizado)
	# A tutora (nó filho, conectada antes) marca log_visto; aqui só se confere se a saída pode abrir.
	GameState.log_consultado.connect(func(_branch: String) -> void: _on_commit_realizado({}))
	exit_area.unlocked_entered.connect(_on_exit_area_unlocked_entered)
	victory_screen.proxima_fase_pressed.connect(_on_proxima_fase_pressed)

func _on_proxima_fase_pressed() -> void:
	# Sai pelo portal: o FaseManager limpa o temporário e abre a entrada da fase seguinte.
	FaseManager.concluir_fase_e_avancar()

func _on_commit_realizado(_commit_info: Dictionary) -> void:
	# A saída só abre quando TODOS os arquivos da fase foram registrados (a IA avisa o que falta)
	# e o aluno leu a história que construiu (git log), que fecha a fase.
	if GameState.commits.is_empty() or not GameState.arquivos_pendentes(_arquivos_requeridos).is_empty():
		return
	if GameState.progresso_tutoria.get("log_visto", false):
		exit_area.unlock()

func _on_exit_area_unlocked_entered() -> void:
	if fase_concluida:
		return
	fase_concluida = true
	print("[Fase 1] CONDIÇÃO DE VITÓRIA ATINGIDA!")
	victory_screen.mostrar()
