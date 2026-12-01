extends Node
## Ferramenta de verificação visual (não faz parte do jogo): abre as fases, aciona os auxílios da trilha
## pedagógica (painel do repositório, previsão, "você faz", dicas, cartão da fase) e grava prints.
## Precisa de janela. Uso:
##   godot --path . --resolution 1280x720 res://tools/capturar_trilha.tscn -- <pasta_de_saida>

var _saida: String = "user://capturas_trilha"
var _atual: Node


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_saida = args[0]
	DirAccess.make_dir_recursive_absolute(_saida)
	Diario.persistir = false
	Telemetria.ativa = false
	if not "--so-dialogo" in args:
		await _prologo()
	if "--so-prologo" in args:
		get_tree().quit()
		return
	await _triagem()
	await _mural()
	await _reset()
	await _glossario()
	print("[Trilha] pronto.")
	get_tree().quit()


func _abrir(caminho: String) -> Node:
	if _atual and is_instance_valid(_atual):
		_atual.queue_free()
		await get_tree().process_frame
	get_tree().paused = false
	GameState.resetar_repositorio()
	_atual = (load(caminho) as PackedScene).instantiate()
	add_child(_atual)
	await _esperar(0.8)
	return _atual


func _esperar(segundos: float) -> void:
	await get_tree().create_timer(segundos, true, false, true).timeout


func _foto(nome: String) -> void:
	await _esperar(0.3)
	await RenderingServer.frame_post_draw
	var imagem := get_viewport().get_texture().get_image()
	imagem.save_png(_saida.path_join(nome + ".png"))
	print("[Trilha] ", nome)


func _terminal() -> Node:
	return get_tree().get_first_node_in_group("terminal_ui")


func _digitar(comando: String) -> void:
	_terminal()._ao_digitar(comando)
	await _esperar(0.3)


func _fechar_dialogo() -> void:
	for d in get_tree().get_nodes_in_group("sistema_pausavel"):
		if d.has_method("finalizar_dialogo") and d.panel and d.panel.visible:
			d.finalizar_dialogo()


func _triagem() -> void:
	await _abrir("res://fases/triagem/triagem.tscn")
	await _esperar(5.0)
	await _foto("00c_dialogo")
	if "--so-dialogo" in OS.get_cmdline_user_args():
		get_tree().quit()
		return
	_fechar_dialogo()
	await _esperar(0.3)
	await _foto("01_triagem_inicio")
	for item in get_tree().get_nodes_in_group(ItemColetavel.GRUPO_ARQUIVOS):
		GameState.coletar_arquivo_no_mapa(item.nome_do_item)
	GameState.sincronizar_inventario_com_git()
	_terminal().abrir()
	await _digitar("git init")
	await _digitar("git status")
	await _esperar(0.5)
	await _foto("02_previsao_add")
	var previsao := get_tree().get_first_node_in_group(PerguntaPrevisao.GRUPO) as PerguntaPrevisao
	if previsao and previsao.visible:
		previsao._escolher(1)
		await _foto("03_previsao_respondida")
		previsao._fechar()
	var primeiro: String = GameState.working_directory[0]
	await _digitar("git add " + primeiro)
	var p2 := get_tree().get_first_node_in_group(PerguntaPrevisao.GRUPO) as PerguntaPrevisao
	if p2 and p2.visible:
		p2._escolher(0)
		p2._fechar()
	await _digitar("git commit -m \"primeiro\"")
	_terminal().fechar()
	await _esperar(0.6)
	await _foto("04_triagem_voce_faz")
	var tutora := _atual.get_node("Tutora") as TutoraFase1
	tutora.pedir_dica("captura")
	await _foto("05_dica_nivel_1")
	_terminal().abrir()
	await _digitar("git add .")
	await _digitar("git commit -m \"resto\"")
	await _digitar("git log")
	await _foto("06_terminal_log")
	_terminal().fechar()
	_atual.get_node("VictoryScreen").mostrar()
	await _foto("07_cartao_da_fase")
	get_tree().paused = false


func _mural() -> void:
	await _abrir("res://fases/mural/mural.tscn")
	await _foto("08_mural_painel")


func _reset() -> void:
	await _abrir("res://fases/reset/reset.tscn")
	await _foto("09_reset_inicio")
	_terminal().abrir()
	await _digitar("git reset --soft HEAD~1")
	var p := get_tree().get_first_node_in_group(PerguntaPrevisao.GRUPO) as PerguntaPrevisao
	if p and p.visible:
		p._escolher(0)
		p._fechar()
	await _digitar("git commit -m \"planta\"")
	await _digitar("git reset --hard HEAD~1")
	_terminal().fechar()
	await _esperar(2.5)
	await _foto("10_reset_purga")
	_terminal().abrir()
	await _digitar("git reflog")
	await _foto("11_reflog")


func _glossario() -> void:
	await _abrir("res://fases/ponte/ponte.tscn")
	var menu := _atual.get_node("PauseMenu")
	menu.abrir()
	menu.get_node("%GlossarioButton").pressed.emit()
	await _foto("12_glossario")
	menu.continuar()


func _prologo() -> void:
	_atual = (load("res://Dialogo/Prologo/CenaPrologo.tscn") as PackedScene).instantiate()
	add_child(_atual)
	await _esperar(5.0)
	await _foto("00a_prologo")
	Input.action_press("ui_accept")
	await _esperar(5.0)
	await _foto("00b_prologo_acelerado")
	Input.action_release("ui_accept")
	_atual.queue_free()
	_atual = null
	await get_tree().process_frame
