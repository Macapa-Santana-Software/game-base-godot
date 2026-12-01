extends Control

# Sinal emitido quando todo o diálogo terminar
signal dialogo_finalizado

@onready var text_label: RichTextLabel = $Panel/MarginContainer/RichTextLabel
@onready var timer: Timer = $Panel/Timer # Se ele estiver dentro do Panel

@export var velocidade_normal: float = 0.03
@export var velocidade_rapida: float = 0.005 # Velocidade ao segurar/apertar Enter
## Segurando ESPAÇO/ENTER: depois deste tempo as falas passam sozinhas, uma a cada `intervalo_segurando`.
@export var atraso_segurando: float = 0.35
@export var intervalo_segurando: float = 0.25

var _tempo_segurando: float = 0.0
var _tempo_desde_completa: float = 0.0

var falas: Array[String] = []
var indice_atual: int = 0
var texto_completo: bool = false

func _ready() -> void:
	# CORREÇÃO NO GODOT 4: O modo correto de atribuição direta é PROCESS_MODE_ALWAYS
	process_mode = PROCESS_MODE_ALWAYS
	
	if timer:
		timer.process_mode = PROCESS_MODE_ALWAYS
		if not timer.timeout.is_connected(_on_timer_timeout):
			timer.timeout.connect(_on_timer_timeout)
	else:
		print("[ERRO CAIXA DIALOGO]: Nó 'Timer' não foi encontrado em $Panel/Timer")
		
	hide() # Começa escondida e invisível


# Função principal: chame isso para iniciar um diálogo de qualquer lugar do jogo
func iniciar_dialogo(novas_falas: Array[String]) -> void:
	if novas_falas.is_empty():
		print("[AVISO CAIXA DIALOGO]: Lista de falas vazia.")
		return
		
	falas = novas_falas
	indice_atual = 0
	show() # Mostra a caixinha
	get_tree().paused = true # Pausa o jogo (congelando física e player)
	exibir_linha()


func exibir_linha() -> void:
	texto_completo = false
	_tempo_desde_completa = 0.0
	timer.wait_time = velocidade_normal
	text_label.text = falas[indice_atual]
	text_label.visible_characters = 0
	timer.start()
	

# Tocar ESPAÇO/ENTER: completa a fala na hora; se ela já estava completa, passa para a próxima.
# Segurar: as falas correm sozinhas. TAB: pula a conversa inteira.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pular_dialogo"):
		get_viewport().set_input_as_handled()
		Telemetria.registrar("dialogo_pulado", {"falas_restantes": falas.size() - indice_atual})
		finalizar()
		return
	# "ui_accept" é o Enter ou Espaço
	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled() # Consome o input para o player não atacar atrás do diálogo
		if not texto_completo:
			_completar_linha()
		else:
			proxima_linha()


func _process(delta: float) -> void:
	if not visible:
		return
	if not Input.is_action_pressed("ui_accept"):
		_tempo_segurando = 0.0
		return
	_tempo_segurando += delta
	if _tempo_segurando < atraso_segurando:
		return
	timer.wait_time = velocidade_rapida
	if texto_completo:
		_tempo_desde_completa += delta
		if _tempo_desde_completa >= intervalo_segurando:
			proxima_linha()


func _completar_linha() -> void:
	timer.stop()
	text_label.visible_characters = -1
	texto_completo = true
	_tempo_desde_completa = 0.0


func proxima_linha() -> void:
	indice_atual += 1
	if indice_atual < falas.size():
		exibir_linha()
	else:
		finalizar()


func finalizar() -> void:
	hide() # Esconde a caixinha
	get_tree().paused = false # Despausa o mundo do jogo
	dialogo_finalizado.emit() # Avisa que acabou


func _on_timer_timeout() -> void:
	if text_label.visible_characters < text_label.text.length():
		text_label.visible_characters += 1
		timer.start()
	else:
		texto_completo = true
		_tempo_desde_completa = 0.0
		timer.stop()
