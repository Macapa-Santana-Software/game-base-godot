extends Node2D
## Script de DUAS fases que dividem o cenário de concreto (escolhidas pelo export `variante`):
##
## Fase 6 — "Ponto de Retorno" (variante "retorno"): desfazer SEM apagar.
##   1. A Ponte       git log + git revert      um commit ruim sabotou a ponte
##   2. O Corredor    git stash + stash pop     trabalho pela metade e uma emergência
##
## Fase 7 — "A Câmara do Reset" (variante "reset"): desfazer APAGANDO, e a rede de segurança.
##   3. A Câmara      git reset --soft / --hard dois commits apressados, dois destinos
##   4. A Purga       git reflog + reset        um reset --hard que não foi seu apaga o mapa da saída
##
## A Fase 7 NÃO fecha a história: ao fim, o log mostra um commit fantasma que o jogador não criou
## e não consegue ler. O portal abre, mas a pergunta fica (assunto da fase final).
##
## Esta cena só reage: o progresso e os fatos moram em EstadoRetorno (lidos do GameState).
## A IA é a da Fase 1 (TutoraFase1), com o roteiro desta fase (TutoraRetorno).

## Emitido a cada mudança do repositório ou da jornada (os filhos redesenham/reavaliam).
signal mudou
## Momentos da história para a IA comentar: "z1_ok", "z2_ok", "soft_ok", "commit_ok",
## "z3b_setup", "hard_ok", "purga", "reflog_ok", "alavanca", "restaurou".
signal evento(nome: String)

## Flags que, ao virarem verdadeiras, geram um `evento` (uma vez cada).
const MARCOS: Array[String] = ["z1_ok", "z2_ok", "soft_ok", "commit_ok", "z3b_setup", "hard_ok", "purga", "reflog_ok"]
## Segundos entre fechar o terminal (depois do reset --hard do jogador) e a Purga.
const ATRASO_PURGA := 1.2

## "retorno" (Fase 6: revert e stash) ou "reset" (Fase 7: reset e reflog).
@export_enum("retorno", "reset") var variante: String = "retorno"

## A porta da inspeção só existe no Corredor (Fase 6). A da Câmara fica sempre fechada: é o fim do
## Corredor na Fase 6 e a parede de entrada da Câmara na Fase 7.
@onready var porta_inspecao: PortaMural = get_node_or_null("Portas/PortaInspecao")
@onready var portal: ExitArea = $PortalSaida
@onready var victory_screen: CanvasLayer = $VictoryScreen
@onready var limite_sup_esq: Marker2D = $Limites/SupEsq
@onready var limite_inf_dir: Marker2D = $Limites/InfDir
@onready var caixa_dialogo: Control = $DialogoHistoria/CaixaDialogo
@onready var eco: EcoEidolon = $EcoEidolon

## Arte da Fase 6 aplicada aos objetos compartilhados (Obelisco e portal): concreto e sinalização.
@export var textura_plataforma: Texture2D
@export var textura_portal: Texture2D
@export var cor_luz: Color = Color("F2C230")
## Onde o Eidolon aparece no fim, do outro lado, vendo o commit fantasma.
@export var posicao_final_eidolon: Vector2 = Vector2(1180, 170)

var fase_concluida: bool = false
var _terminal_aberto: bool = false
var _final_pendente: bool = false
var _purga_pendente: bool = false
var _marcos_avisados: Dictionary = {}


func _enter_tree() -> void:
	add_to_group("fase_6")
	# O repositório da fase é montado antes dos filhos (a tutora da cena já o encontra pronto).
	EstadoRetorno.construir(variante)


func _ready() -> void:
	_aplicar_tema()
	_configurar_camera()
	# Quem já estava concluído ao carregar (recarga por derrota) não dispara falas de novo.
	for marco in MARCOS:
		_marcos_avisados[marco] = EstadoRetorno.flag(marco)

	GameState.commit_realizado.connect(_on_repositorio_mudou.unbind(1))
	GameState.reset_realizado.connect(_on_repositorio_mudou.unbind(3))
	GameState.revert_realizado.connect(_on_repositorio_mudou.unbind(2))
	GameState.stash_guardado.connect(_on_repositorio_mudou.unbind(1))
	GameState.stash_aplicado.connect(_on_repositorio_mudou.unbind(1))
	GameState.arquivos_preparados.connect(_on_repositorio_mudou.unbind(1))
	GameState.arquivo_coletado.connect(_on_repositorio_mudou.unbind(1))
	GameState.log_consultado.connect(_on_log_consultado)
	GameState.reflog_consultado.connect(_on_reflog_consultado)
	GameState.terminal_aberto.connect(func() -> void: _terminal_aberto = true)
	GameState.terminal_fechado.connect(_on_terminal_fechado)

	portal.unlocked_entered.connect(_on_portal_unlocked_entered)
	victory_screen.proxima_fase_pressed.connect(_on_proxima_fase_pressed)
	notificar()


## O fim da fase: o Eidolon, do outro lado do corredor, vê o commit fantasma e diz uma única frase, sem emoção.
## Espera o terminal fechar (o diálogo pausa o jogo).
func _on_terminal_fechado() -> void:
	_terminal_aberto = false
	_tentar_purga.call_deferred()
	_tentar_final.call_deferred()


## A Purga (Fase 7) acontece com o terminal fechado: o jogador VÊ o mapa virar poeira, sem ter digitado nada.
func _tentar_purga() -> void:
	if not _purga_pendente or _terminal_aberto:
		return
	_purga_pendente = false
	await get_tree().create_timer(ATRASO_PURGA).timeout
	EstadoRetorno.executar_purga()
	notificar()


func _tentar_final() -> void:
	if not _final_pendente or _terminal_aberto or get_tree().paused:
		return
	_final_pendente = false
	eco.aparecer_em(posicao_final_eidolon)
	var falas: Array[String] = ["Eidolon: Esse hash... eu o conheço."]
	caixa_dialogo.dialogo_finalizado.connect(eco.sumir, CONNECT_ONE_SHOT)
	caixa_dialogo.iniciar_dialogo(falas)


func _aplicar_tema() -> void:
	for nome in ["ObeliscoArea1", "ObeliscoArea2", "ObeliscoArea2B", "ObeliscoArea3"]:
		var obelisco := get_node_or_null(nome)
		if obelisco == null:
			continue
		var plataforma := obelisco.get_node_or_null("Plataforma") as Sprite2D
		if plataforma and textura_plataforma:
			plataforma.texture = textura_plataforma
		var luz := obelisco.get_node_or_null("Luz") as PointLight2D
		if luz:
			luz.color = cor_luz
	var visual_portal := $PortalSaida.get_node_or_null("Portal") as Sprite2D
	if visual_portal and textura_portal:
		visual_portal.texture = textura_portal
	var luz_portal := $PortalSaida.get_node_or_null("Luz") as PointLight2D
	if luz_portal:
		luz_portal.color = cor_luz


func _configurar_camera() -> void:
	var limites: Array[Vector2] = [limite_sup_esq.global_position, limite_inf_dir.global_position]
	LevelManager.ChangeTilemapsBounds(limites)


func _on_log_consultado(_branch: String) -> void:
	EstadoRetorno.marcar("log_visto")
	notificar()


func _on_reflog_consultado() -> void:
	if EstadoRetorno.flag("purga"):
		EstadoRetorno.marcar("reflog_visto")
	notificar()


func _on_repositorio_mudou() -> void:
	notificar()


## Reavalia a jornada, atualiza o mundo e avisa os filhos. Também é chamada pelas alavancas e altares.
func notificar() -> void:
	EstadoRetorno.avancar()
	_atualizar_mundo()
	mudou.emit()
	for marco in MARCOS:
		if EstadoRetorno.flag(marco) and not _marcos_avisados.get(marco, false):
			_marcos_avisados[marco] = true
			evento.emit(marco)
			if marco == "hard_ok" and variante == EstadoRetorno.VARIANTE_RESET:
				_purga_pendente = true
				_tentar_purga()
			if marco == "reflog_ok":
				_final_pendente = true
				_tentar_final()


## A fase terminou? (Fase 6: trabalho de volta depois da emergência. Fase 7: o mapa recuperado.)
func concluida() -> bool:
	if variante == EstadoRetorno.VARIANTE_RESET:
		return EstadoRetorno.flag("reflog_ok")
	return EstadoRetorno.flag("z2_ok")


func _atualizar_mundo() -> void:
	if porta_inspecao:
		porta_inspecao.definir_aberta(EstadoRetorno.flag("inspecao_ok"))
	if concluida() and portal.locked:
		portal.unlock()


func _on_portal_unlocked_entered() -> void:
	if fase_concluida:
		return
	fase_concluida = true
	print("[%s] CONDIÇÃO DE VITÓRIA ATINGIDA!" % name)
	victory_screen.mostrar()


func _on_proxima_fase_pressed() -> void:
	# Sai pelo portal: o FaseManager limpa o temporário e abre a entrada da fase seguinte.
	FaseManager.concluir_fase_e_avancar()
