extends CanvasLayer

# Usamos caminhos flexíveis e checagem de segurança para não travar o jogo se sumirem
var panel: Panel
var text_label: RichTextLabel
var text_timer: Timer

@export var velocidade_normal: float = 0.03
@export var velocidade_rapida: float = 0.005

const PREFIXO_IA := "🤖 [color=#51CF66][IA]:[/color] "

# Os nomes dos arquivos NÃO ficam aqui: vêm dos itens colocados no mapa (grupo
# "arquivo_coletavel"), para a fala da IA nunca divergir do que existe na fase.
var falas_fase_1: Array[String] = []

func _montar_falas() -> Array[String]:
	var nomes: Array[String] = []
	for item in get_tree().get_nodes_in_group(ItemColetavel.GRUPO_ARQUIVOS):
		nomes.append("`%s`" % item.nome_do_item)

	var fala_arquivos := PREFIXO_IA + "Eu vi alguns pedaços de código importantes jogados pelo chão da sala"
	if nomes.is_empty():
		fala_arquivos += "."
	else:
		fala_arquivos += " (%s)." % _juntar_com_e(nomes)

	return [
		PREFIXO_IA + "Bip... bop... Conexão estabelecida!",
		PREFIXO_IA + "Alguém aí? Ah, oi, Walker! Sou a IA assistente deste fragmento... ou o que sobrou de mim.",
		PREFIXO_IA + "O sistema central entrou em colapso total. Tá uma bagunça completa por aqui, e nada está registrado.",
		fala_arquivos,
		PREFIXO_IA + "Vamos usar o Git: ele tira \"fotos\" (save points) do projeto. Pegue os arquivos e aperte T no Terminal. Eu explico cada passo e anoto o próximo no quadro."
	]

# ["a", "b", "c"] -> "a, b e c"
func _juntar_com_e(itens: Array[String]) -> String:
	if itens.size() <= 1:
		return "".join(itens)
	var inicio := ", ".join(itens.slice(0, itens.size() - 1))
	return "%s e %s" % [inicio, itens[itens.size() - 1]]

var indice_atual: int = 0
var texto_completo: bool = false
var _bloqueado_pelo_menu_pausa: bool = false

func _ready() -> void:
	print("[SISTEMA] Script 'fase_1_dialogos.gd' FOI CARREGADO com sucesso!")

	# Configuração do modo de processamento global da UI
	process_mode = PROCESS_MODE_ALWAYS
	add_to_group("sistema_pausavel")

	# Vinculação segura dos nós para descobrir se o Claude Code mudou os nomes deles
	panel = find_child("Panel", true, false) as Panel
	text_label = find_child("RichTextLabel", true, false) as RichTextLabel
	text_timer = find_child("TimerTexto", true, false)
	
	# Se algum nó estiver faltando, o jogo não vai mais travar em silêncio! Ele vai gritar no log:
	if not panel:
		print("[ERRO CRÍTICO] O nó 'Panel' não foi encontrado na CenaFase1!")
		return
	if not text_label:
		print("[ERRO CRÍTICO] O nó 'RichTextLabel' não foi encontrado dentro do Panel!")
		return
	if not text_timer:
		# Se ele não achou com o nome 'TimerTexto', vamos tentar criar um por código para salvar a cena!
		print("[AVISO] Nó 'TimerTexto' não encontrado. Criando um via código...")
		text_timer = Timer.new()
		panel.add_child(text_timer)
	
	# Configurações iniciais seguras
	panel.hide()
	text_timer.process_mode = PROCESS_MODE_ALWAYS
	text_timer.one_shot = true # Evita bugs de loop infinito no Godot 4
	if not text_timer.timeout.is_connected(_on_text_timer_timeout):
		text_timer.timeout.connect(_on_text_timer_timeout)
	
	print("[IA FASE 1]: Iniciando contagem regressiva de 3 segundos...")
	var start_timer = Timer.new()
	start_timer.wait_time = 3.0
	start_timer.one_shot = true
	start_timer.process_mode = PROCESS_MODE_PAUSABLE # Trava se o player pausar o jogo antes
	start_timer.timeout.connect(_on_start_dialog_timeout)
	add_child(start_timer)
	start_timer.start()

func _on_start_dialog_timeout() -> void:
	print("[IA FASE 1]: 3 segundos se passaram! Chamando iniciar_dialogo()...")
	iniciar_dialogo()

func iniciar_dialogo() -> void:
	indice_atual = 0
	falas_fase_1 = _montar_falas()
	panel.show()
	get_tree().paused = true # Congela o resto do jogo
	exibir_linha()

func exibir_linha() -> void:
	texto_completo = false
	_tempo_desde_completa = 0.0
	text_timer.stop() # Para o timer anterior por segurança
	text_timer.wait_time = velocidade_normal
	text_label.text = falas_fase_1[indice_atual]
	text_label.visible_characters = 0
	text_timer.start()

func pausar() -> void:
	if not panel or not panel.visible:
		return
	_bloqueado_pelo_menu_pausa = true
	text_timer.stop()

func despausar() -> void:
	if not _bloqueado_pelo_menu_pausa:
		return
	_bloqueado_pelo_menu_pausa = false
	if not texto_completo:
		text_timer.start()

## Segurando ESPAÇO/ENTER: depois deste tempo as falas passam sozinhas, uma a cada `intervalo_segurando`.
@export var atraso_segurando: float = 0.35
@export var intervalo_segurando: float = 0.25
var _tempo_segurando: float = 0.0
var _tempo_desde_completa: float = 0.0

# Tocar ESPAÇO/ENTER: completa a fala na hora; se ela já estava completa, passa para a próxima.
# Segurar: as falas correm sozinhas. TAB: pula a conversa inteira.
func _input(event: InputEvent) -> void:
	if _bloqueado_pelo_menu_pausa or not panel or not panel.visible:
		return
	if event.is_action_pressed("pular_dialogo"):
		get_viewport().set_input_as_handled()
		Telemetria.registrar("dialogo_pulado", {"falas_restantes": falas_fase_1.size() - indice_atual})
		finalizar_dialogo()
		return
	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		if not texto_completo:
			_completar_linha()
		else:
			proxima_linha()

func _process(delta: float) -> void:
	if _bloqueado_pelo_menu_pausa or not panel or not panel.visible:
		return
	if not Input.is_action_pressed("ui_accept"):
		_tempo_segurando = 0.0
		return
	_tempo_segurando += delta
	if _tempo_segurando < atraso_segurando:
		return
	text_timer.wait_time = velocidade_rapida
	if texto_completo:
		_tempo_desde_completa += delta
		if _tempo_desde_completa >= intervalo_segurando:
			proxima_linha()

func _completar_linha() -> void:
	text_timer.stop()
	text_label.visible_characters = -1
	texto_completo = true
	_tempo_desde_completa = 0.0

func proxima_linha() -> void:
	indice_atual += 1
	if indice_atual < falas_fase_1.size():
		exibir_linha()
	else:
		finalizar_dialogo()

func finalizar_dialogo() -> void:
	print("[IA FASE 1]: Diálogo concluído! Despausando o jogo.")
	panel.hide()
	get_tree().paused = false # Devolve o controle ao jogador

func _on_text_timer_timeout() -> void:
	if text_label.visible_characters < text_label.text.length():
		text_label.visible_characters += 1
		text_timer.start() # Reinicia o timer para a próxima letra de forma limpa
	else:
		texto_completo = true
		_tempo_desde_completa = 0.0
