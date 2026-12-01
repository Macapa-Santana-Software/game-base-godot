extends CanvasLayer
## Prólogo: o texto da história de abertura sobe pela tela (como uma abertura de filme).
## Segurar ESPAÇO/ENTER acelera; ESC (ou o botão PULAR) pula direto para a primeira fase.
## O texto, as cores e o layout ficam na cena (CenaPrologo.tscn), editáveis no Inspetor.

## Pixels por segundo na velocidade normal.
@export var velocidade: float = 12.0
## Quantas vezes mais rápido enquanto o jogador segura ESPAÇO/ENTER.
@export var multiplicador_acelerado: float = 6.0
## Espera, em segundos, depois que o texto inteiro passou, antes de abrir a fase.
@export var espera_final: float = 1.0

@onready var _janela: Control = %Janela
@onready var _texto: Control = %Texto
@onready var _pular: Button = %Pular
@onready var _fade: ColorRect = %Fade

var _terminou: bool = false
var _acelerou: bool = false


func _ready() -> void:
	_pular.pressed.connect(_encerrar.bind(true))
	# O texto começa logo abaixo da área visível e sobe (depois do primeiro layout, com o tamanho certo).
	(func() -> void: _texto.position.y = _janela.size.y).call_deferred()
	_fade.color.a = 1.0
	create_tween().tween_property(_fade, "color:a", 0.0, 0.8)


func _process(delta: float) -> void:
	if _terminou:
		return
	var acelerando := Input.is_action_pressed("ui_accept")
	if acelerando:
		_acelerou = true
	_texto.position.y -= velocidade * (multiplicador_acelerado if acelerando else 1.0) * delta
	# Fim: a última linha saiu pelo topo.
	if _texto.position.y + _texto.size.y < 0.0:
		_encerrar(false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		_encerrar(true)
		get_viewport().set_input_as_handled()


func _encerrar(pulou: bool) -> void:
	if _terminou:
		return
	_terminou = true
	Telemetria.registrar("prologo", {"pulou": pulou, "acelerou": _acelerou})
	var tween := create_tween()
	if not pulou:
		tween.tween_interval(espera_final)
	tween.tween_property(_fade, "color:a", 1.0, 0.5)
	tween.tween_callback(_abrir_primeira_fase)


func _abrir_primeira_fase() -> void:
	FaseManager.current_level_index = 0
	get_tree().change_scene_to_file(FaseManager.FASES[0])
