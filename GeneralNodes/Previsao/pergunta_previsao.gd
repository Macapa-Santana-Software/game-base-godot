class_name PerguntaPrevisao extends CanvasLayer
## "Antes de rodar: o que vai acontecer?" Pergunta de múltipla escolha que a IA faz antes do
## primeiro uso de um comando-chave (docs/TRILHA_PEDAGOGICA.md §7). Prever antes de executar faz o
## aluno montar o modelo mental; o resultado do comando confirma ou corrige a previsão.
##
## Uso (pela tutora): perguntar({pergunta, opcoes: [3 textos], correta: int, explicacao})
## e esperar `respondida(indice, acertou)`. Funciona com o jogo pausado (por cima do terminal).

signal respondida(indice: int, acertou: bool)

const GRUPO := "pergunta_previsao"
const COR_CERTA := Color("51CF66")
const COR_ERRADA := Color("FF6B6B")

@onready var _pergunta: Label = %Pergunta
@onready var _opcoes: Array[Button] = [%Opcao1, %Opcao2, %Opcao3]
@onready var _retorno: Label = %Retorno
@onready var _continuar: Button = %Continuar

var _dados: Dictionary = {}
var _escolha: int = -1


func _ready() -> void:
	add_to_group(GRUPO)
	hide()
	for i in range(_opcoes.size()):
		_opcoes[i].pressed.connect(_escolher.bind(i))
	_continuar.pressed.connect(_fechar)


func perguntar(dados: Dictionary) -> void:
	_dados = dados
	_escolha = -1
	_pergunta.text = str(dados.get("pergunta", ""))
	var textos: Array = dados.get("opcoes", [])
	for i in range(_opcoes.size()):
		var botao := _opcoes[i]
		botao.visible = i < textos.size()
		botao.disabled = false
		botao.modulate = Color.WHITE
		if botao.visible:
			botao.text = "%d) %s" % [i + 1, str(textos[i])]
	_retorno.hide()
	_continuar.hide()
	show()
	# Sem foco automático numa alternativa: a borda acesa pareceria uma sugestão de resposta.
	# O teclado escolhe com 1, 2 e 3.
	get_viewport().gui_release_focus()


func _escolher(indice: int) -> void:
	if _escolha >= 0:
		return
	_escolha = indice
	var correta := int(_dados.get("correta", 0))
	for i in range(_opcoes.size()):
		_opcoes[i].disabled = true
		if i == correta:
			_opcoes[i].modulate = COR_CERTA
		elif i == indice:
			_opcoes[i].modulate = COR_ERRADA
	var acertou := indice == correta
	_retorno.text = ("Boa previsão! " if acertou else "Quase. ") + str(_dados.get("explicacao", ""))
	_retorno.modulate = COR_CERTA if acertou else Color("FFE08A")
	_retorno.show()
	_continuar.show()
	_continuar.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	var tecla: int = event.keycode
	if _escolha < 0 and tecla >= KEY_1 and tecla <= KEY_3:
		_escolher(tecla - KEY_1)
		get_viewport().set_input_as_handled()


func _fechar() -> void:
	hide()
	respondida.emit(_escolha, _escolha == int(_dados.get("correta", 0)))
	# Devolve o foco ao campo do terminal, se ele estiver aberto.
	var terminal = get_tree().get_first_node_in_group("terminal_ui")
	if terminal and terminal.visible and terminal.get("campo_texto"):
		terminal.campo_texto.grab_focus()
