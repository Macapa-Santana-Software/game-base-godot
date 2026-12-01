extends CanvasLayer

## Emitido quando o jogador clica em "PRÓXIMA FASE".
## Ouvido pela fase, que resolve a troca via FaseManager.
signal proxima_fase_pressed

const GRUPO := "victory_screen"
const DURACAO_FADE := 0.25

## Cartão de cada fase, pela CENA (não pela posição: a trilha pode ser reordenada no FaseManager).
## mensagem: o que você fez; comandos: o que aprendeu; uso: quando usar isso num projeto de verdade.
## Fases sem entrada usam a mensagem genérica (e escondem o resto).
const CARTOES := {
	"res://fases/triagem/triagem.tscn": {
		"mensagem": "Você registrou o primeiro estado desta realidade.",
		"comandos": "git init   git status   git add\ngit commit   git log",
		"uso": "Ao começar um projeto: git init uma vez. Depois, a cada parte que funciona: git add + git commit com uma mensagem clara.",
	},
	"res://fases/mural/mural.tscn": {
		"mensagem": "O mural foi restaurado sem perder o seu trabalho.",
		"comandos": "git diff   git restore\ngit restore --staged",
		"uso": "Antes de cada commit, git diff para revisar. Errou um arquivo? git restore o volta ao último commit.",
	},
	"res://fases/ponte/ponte.tscn": {
		"mensagem": "A ponte voltou: você consertou numa cópia segura e trouxe de volta.",
		"comandos": "git branch   git switch\ngit merge",
		"uso": "Toda funcionalidade nova numa branch própria. Quando estiver pronta, merge na main.",
	},
	"res://fases/ecos/ecos.tscn": {
		"mensagem": "Duas realidades convergiram em uma só história.",
		"comandos": "git branch   git switch\ngit merge   git log",
		"uso": "Duas pessoas (ou duas ideias) em branches diferentes ao mesmo tempo: o merge junta as duas linhas num commit com dois pais.",
	},
	"res://fases/conflito/conflito.tscn": {
		"mensagem": "As linhas se encontraram: você resolveu um conflito.",
		"comandos": "git merge   git diff\ngit add   git merge --abort",
		"uso": "Conflito aparece quando duas branches mudam a mesma linha. Leia os dois lados, edite, git add e git commit.",
	},
	"res://fases/retorno/retorno.tscn": {
		"mensagem": "Você voltou atrás duas vezes, sem apagar nada.",
		"comandos": "git revert   git stash\ngit stash pop",
		"uso": "Commit errado que já foi compartilhado? git revert. Precisa largar o que está fazendo por um instante? git stash.",
	},
	"res://fases/reset/reset.tscn": {
		"mensagem": "O reset apagou, e o reflog lembrou.",
		"comandos": "git reset --soft   git reset --hard\ngit reflog",
		"uso": "reset só em commits que ainda não saíram da sua máquina. Perdeu algo? git reflog mostra onde o HEAD esteve.",
	},
}
const MENSAGEM_GENERICA := "Objetivo cumprido. A realidade avança."
const TITULO_FIM := "A CÂMARA DO RESET"
const MENSAGEM_FIM := "Um registro ficou para trás.\nNenhuma branch aponta para ele."

@onready var raiz: Control = %Control
@onready var titulo_label: Label = %TituloLabel
@onready var mensagem_label: Label = %MensagemLabel
@onready var separador: HSeparator = %Separador
@onready var comandos_titulo: Label = %ComandosTitulo
@onready var comandos_label: Label = %ComandosLabel
@onready var uso_titulo: Label = %UsoTitulo
@onready var uso_label: Label = %UsoLabel
@onready var proxima_fase_button: Button = %ProximaFaseButton

func _ready() -> void:
	add_to_group(GRUPO)
	hide()
	proxima_fase_button.pressed.connect(_on_proxima_fase_pressed)

func mostrar() -> void:
	Telemetria.fase_concluida()
	_preencher_textos()
	show()
	get_tree().paused = true
	raiz.modulate.a = 0.0
	create_tween().tween_property(raiz, "modulate:a", 1.0, DURACAO_FADE)
	if proxima_fase_button.visible:
		proxima_fase_button.grab_focus()

func _preencher_textos() -> void:
	# Fase aberta direto (editor/F6): alinha o índice com a cena antes de ler o número.
	FaseManager.sincronizar_com_cena_atual()
	if not FaseManager.has_next_phase():
		_mostrar_fim_de_jogo()
		return
	var numero: int = FaseManager.get_current_phase_number()
	var resumo: Dictionary = cartao_da_fase()
	titulo_label.text = "FASE %d CONCLUÍDA" % numero
	mensagem_label.text = resumo.get("mensagem", MENSAGEM_GENERICA)

	var tem_comandos := resumo.has("comandos")
	separador.visible = tem_comandos
	comandos_titulo.visible = tem_comandos
	comandos_label.visible = tem_comandos
	comandos_label.text = resumo.get("comandos", "")
	uso_titulo.visible = resumo.has("uso")
	uso_label.visible = resumo.has("uso")
	uso_label.text = resumo.get("uso", "")
	proxima_fase_button.show()

## O cartão da cena atual ({} se ela não tem um).
func cartao_da_fase() -> Dictionary:
	var cena := get_tree().current_scene
	return CARTOES.get(cena.scene_file_path if cena else "", {})


## Última fase da sequência: só uma mensagem de fim de jogo (sem resumo de comandos nem botão).
func _mostrar_fim_de_jogo() -> void:
	titulo_label.text = TITULO_FIM
	mensagem_label.text = MENSAGEM_FIM
	separador.hide()
	comandos_titulo.hide()
	comandos_label.hide()
	uso_titulo.hide()
	uso_label.hide()
	proxima_fase_button.hide()

func _on_proxima_fase_pressed() -> void:
	proxima_fase_pressed.emit()
