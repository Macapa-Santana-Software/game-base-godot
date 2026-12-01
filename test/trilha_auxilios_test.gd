extends Node
## Teste dos auxílios da trilha pedagógica (docs/TRILHA_PEDAGOGICA.md §5 e §7), jogando a Fase 1 pelo
## interpretador do terminal: previsão antes do add, etapa "você faz" depois do primeiro commit,
## dicas em níveis, comandos conhecidos liberados, o git log que fecha a fase, o painel do
## repositório e a telemetria. Sai com código 1 se algo falhar.

const CenaFase1 := preload("res://fases/triagem/triagem.tscn")
const CenaReset := preload("res://fases/reset/reset.tscn")

var _falhas: int = 0
var _total: int = 0


func _ok(condicao: bool, descricao: String) -> void:
	_total += 1
	if condicao:
		print("  OK     " + descricao)
	else:
		_falhas += 1
		print("  FALHA  " + descricao)


func _frames(n: int = 3) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _ready() -> void:
	var persistia: bool = Diario.persistir
	Diario.persistir = false
	Telemetria.somente_memoria = true
	await _testar_fase_1()
	await _testar_conhecidos()
	await _testar_glossario()
	await _testar_dialogos()
	Telemetria.somente_memoria = false
	Diario.persistir = persistia
	GameState.resetar_repositorio()
	get_tree().paused = false
	print("[TESTE TRILHA] %d verificações, %d falhas" % [_total, _falhas])
	get_tree().quit(1 if _falhas > 0 else 0)


func _eventos(tipo: String) -> Array:
	return Telemetria.eventos().filter(func(e: Dictionary) -> bool: return e["tipo"] == tipo)


func _testar_fase_1() -> void:
	print("— Fase 1: previsão, você faz, dicas, log e painel —")
	var fase := CenaFase1.instantiate()
	add_child(fase)
	await _frames(4)
	# O diálogo de abertura pausa a árvore depois de 3 s: aqui não precisamos dele.
	fase.get_node("DialogoFase1").queue_free()
	var tutora := fase.get_node("Tutora") as TutoraFase1
	var previsao := fase.get_node("PerguntaPrevisao") as PerguntaPrevisao
	var painel := fase.get_node("PainelRepositorio") as PainelRepositorio
	var portal := fase.get_node("ExitArea") as ExitArea
	var terminal := TerminalCommandInterpreter.new()
	add_child(terminal)
	terminal.configurar_comandos(["help", "init", "status", "add", "commit", "log"])

	_ok(tutora != null and previsao != null and painel != null, "a fase tem tutora, pergunta de previsão e painel do repositório na cena")
	_ok(tutora.log_no_fim, "a cena liga o git log no fim da Fase 1")

	for item in get_tree().get_nodes_in_group(ItemColetavel.GRUPO_ARQUIVOS):
		GameState.coletar_arquivo_no_mapa(item.nome_do_item)
	GameState.sincronizar_inventario_com_git()
	GameState.terminal_aberto.emit()
	await _frames()

	# --- telemetria de comandos
	terminal.execute_command("git commit -m x")
	terminal.execute_command("git init")
	var comandos := _eventos("comando")
	_ok(comandos.size() >= 2, "a telemetria registra os comandos digitados")
	_ok(comandos.size() >= 2 and comandos[-2]["ok"] == false and comandos[-1]["ok"] == true,
		"a telemetria marca o comando que falhou e o que deu certo")

	terminal.execute_command("git status")
	await _frames(4)
	# --- previsão antes do add
	_ok(tutora._estado() == "add", "estado: add")
	_ok(previsao.visible, "antes do primeiro add, a IA pergunta o que vai acontecer")
	previsao._escolher(1)
	_ok(previsao.get_node("%Retorno").visible, "a resposta mostra o retorno (certo ou errado, com explicação)")
	previsao._fechar()
	await _frames()
	var previsoes := _eventos("previsao")
	_ok(previsoes.size() == 1 and previsoes[0]["acertou"] == true, "a telemetria registra a previsão e se acertou")

	terminal.execute_command("git add main.gd")
	await _frames(3)
	if previsao.visible:  # previsão do commit
		previsao._escolher(2)
		previsao._fechar()
		await _frames()
	_ok(not tutora._voce_faz(), "antes do primeiro commit ainda é 'fazemos juntos'")
	terminal.execute_command("git commit -m \"primeiro\"")
	await _frames(3)

	# --- você faz
	_ok(tutora._voce_faz(), "depois do primeiro commit, registrar o resto é 'você faz'")
	_ok(tutora.get_node("%Etapa").visible, "o quadro mostra a etiqueta VOCÊ FAZ")
	_ok(not ("git add" in tutora.get_node("%TextoPasso").text), "no 'você faz' o quadro não dá o comando")

	# --- dicas: o objetivo já está no quadro; 1ª dica = conceito, 2ª = comando
	tutora.pedir_dica("teste")
	_ok(tutora._nivel_dica(tutora._estado()) == 2, "a primeira dica pedida é o conceito (nível 2)")
	tutora.pedir_dica("teste")
	await _frames()
	_ok(tutora._nivel_dica(tutora._estado()) == 3, "a segunda dica é o comando (nível 3)")
	_ok("git add" in tutora.get_node("%TextoPasso").text, "com a dica de nível 3 o quadro volta a mostrar o comando")
	var dicas := _eventos("dica")
	_ok(dicas.size() >= 2 and dicas[-1]["nivel"] == 3, "a telemetria registra as dicas e o nível")

	# --- painel do repositório
	terminal.execute_command("git add .")
	painel.atualizar()
	_ok("setup.gd" in painel.get_node("%Caixa").text or "README.md" in painel.get_node("%Caixa").text,
		"o painel mostra os arquivos na caixa (staging)")
	_ok("primeiro" in painel.get_node("%Historico").text, "o painel mostra o histórico")
	terminal.execute_command("git commit -m \"resto\"")
	await _frames(3)

	# --- git log fecha a fase
	_ok(tutora._estado() == "log", "tudo registrado: falta ler a história (git log)")
	_ok(portal.locked, "o portal só abre depois do git log")
	_ok("log" in GameState.comandos_liberados, "o log é liberado no fim")
	terminal.execute_command("git log")
	await _frames(3)
	_ok(tutora._estado() == "concluido" and not portal.locked, "depois do git log, a fase conclui e o portal abre")
	_ok(not _eventos("etapa").is_empty(), "a telemetria registra as etapas pedagógicas")

	GameState.terminal_fechado.emit()
	terminal.queue_free()
	fase.queue_free()
	await _frames()


func _testar_conhecidos() -> void:
	print("— Você faz libera só o que já é conhecido —")
	GameState.resetar_repositorio()
	var fase := CenaReset.instantiate()
	add_child(fase)
	await _frames(4)
	var tutora := fase.get_node("Tutora") as TutoraRetorno
	var terminal := TerminalCommandInterpreter.new()
	add_child(terminal)
	terminal.configurar_comandos(["help", "status", "log", "add", "commit", "reset", "reflog"])
	terminal.execute_command("git reset --soft HEAD~1")
	await _frames(3)
	GameState.staging_area.clear()  # a planta fica solta: estado add_planta
	tutora._atualizar_quadro()
	await _frames()
	_ok(tutora._estado() == "add_planta" and tutora._voce_faz(), "recolocar a planta é 'você faz'")
	_ok("add" in GameState.comandos_liberados, "o add (conhecido) está liberado")
	_ok("reflog" not in GameState.comandos_liberados, "o reflog, que a IA ainda vai apresentar, continua guardado")
	_ok(FaseManager.COMANDOS_APRESENTADOS.size() == FaseManager.FASES.size(), "cada fase da trilha declara os comandos que apresenta")
	_ok(TutoraFase1.so_termo_real("Ponha na caixa ([color=#9AD1FF]staging area[/color]).") == "Ponha na [color=#9AD1FF]staging area[/color].",
		"metáfora que se retira: 'caixa (staging area)' vira só o termo real")
	_ok(TutoraFase1.so_termo_real("A caixa está pronta.") == "A staging area está pronta.", "metáfora que se retira: 'caixa' vira 'staging area'")
	terminal.queue_free()
	fase.queue_free()
	await _frames()


func _testar_glossario() -> void:
	print("— Glossário no menu de pausa —")
	var menu := (load("res://GeneralNodes/PauseMenu/pause_menu.tscn") as PackedScene).instantiate()
	add_child(menu)
	await _frames()
	menu.abrir()
	menu.get_node("%GlossarioButton").pressed.emit()
	await _frames()
	_ok(menu.get_node("%PainelGlossario").visible, "o botão GLOSSÁRIO abre o glossário")
	var texto: String = menu.get_node("%GlossarioLabel").text
	_ok("staging area" in texto and "reflog" in texto and "a caixa" in texto, "o glossário traz o termo real e a metáfora do jogo")
	menu.get_node("%VoltarGlossarioButton").pressed.emit()
	await _frames()
	_ok(not menu.get_node("%PainelGlossario").visible, "VOLTAR fecha o glossário")
	menu.continuar()
	menu.queue_free()
	await _frames()


func _apertar(acao: String) -> void:
	var ev := InputEventAction.new()
	ev.action = acao
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(2)
	var solta := InputEventAction.new()
	solta.action = acao
	solta.pressed = false
	Input.parse_input_event(solta)
	await _frames(2)


func _testar_dialogos() -> void:
	print("— Conversas: avançar, acelerar e pular; prólogo que sobe —")
	var camada := CanvasLayer.new()
	add_child(camada)
	var caixa: Control = (load("res://Dialogo/CaixaDialogo.tscn") as PackedScene).instantiate()
	camada.add_child(caixa)
	await _frames()
	var terminou: Array = [false]
	caixa.dialogo_finalizado.connect(func() -> void: terminou[0] = true)
	var falas: Array[String] = ["Primeira fala, bem comprida para não terminar logo de digitar.", "Segunda fala.", "Terceira fala."]
	caixa.iniciar_dialogo(falas)
	await _frames()
	_ok(not caixa.texto_completo, "a fala começa sendo digitada")
	await _apertar("ui_accept")
	_ok(caixa.texto_completo and caixa.indice_atual == 0, "ESPAÇO completa a fala na hora")
	await _apertar("ui_accept")
	_ok(caixa.indice_atual == 1, "ESPAÇO de novo passa para a próxima fala")
	_ok(caixa.get_node("Panel/Dica").text.contains("TAB"), "a caixa mostra a dica dos controles")
	await _apertar("pular_dialogo")
	_ok(terminou[0] and not caixa.visible, "TAB pula a conversa inteira (e avisa que terminou)")
	_ok(not get_tree().paused, "depois de pular, o jogo volta a rodar")
	_ok(not _eventos("dialogo_pulado").is_empty(), "a telemetria registra a conversa pulada")
	camada.queue_free()

	var prologo: Node = (load("res://Dialogo/Prologo/CenaPrologo.tscn") as PackedScene).instantiate()
	add_child(prologo)
	await _frames(4)
	var texto: Control = prologo.get_node("%Texto")
	var y0 := texto.position.y
	await get_tree().create_timer(0.5).timeout
	_ok(texto.position.y < y0, "o texto do prólogo sobe pela tela")
	prologo.get_node("%Pular").pressed.emit()
	_ok(prologo._terminou and not _eventos("prologo").is_empty() and _eventos("prologo")[-1]["pulou"],
		"PULAR encerra o prólogo (e a telemetria registra)")
	prologo.queue_free()  # antes do fade terminar e trocar de cena
	await _frames()
