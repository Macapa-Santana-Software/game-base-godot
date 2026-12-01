class_name PainelRepositorio extends CanvasLayer
## Painel do repositório: o modelo mental SEMPRE visível (docs/TRILHA_PEDAGOGICA.md §7).
## Três colunas (PASTA, CAIXA, HISTÓRICO) e a linha do HEAD, atualizadas a cada mudança.
## Recolhível pela aba "REPO [R]" (ou tecla R), no canto inferior direito.
##
## Lê o repositório real (GameState). Nas fases com modelo próprio, mostra o modelo da fase:
##   * Mural (ModeloMural): runas alteradas na Oficina (pasta) e no Palco (caixa);
##   * Conflito (ModeloConflito): o estado do merge e o arquivo em conflito.
## Atualiza por um Timer da cena: as fases também mexem no repositório sem emitir sinais.

## Quantos commits do histórico aparecem (os mais recentes).
@export var max_historico: int = 4
## Começa aberto? (A escolha do jogador vale para a sessão inteira.)
@export var aberto_por_padrao: bool = true

const COR_PASTA := "#FF6B6B"
const COR_CAIXA := "#51CF66"
const COR_HIST := "#FFE08A"
const COR_HEAD := "#3DA9FF"
const COR_APAGADO := "#5B6880"

static var _aberto_na_sessao: int = -1  # -1 = ainda não escolhido

@onready var _painel: PanelContainer = %Painel
@onready var _aba: Button = %Aba
@onready var _head: RichTextLabel = %Head
@onready var _pasta: RichTextLabel = %Pasta
@onready var _caixa: RichTextLabel = %Caixa
@onready var _historico: RichTextLabel = %Historico
@onready var _timer: Timer = %Atualizar

var _aberto: bool = true
var _terminal_aberto: bool = false


func _ready() -> void:
	_aberto = aberto_por_padrao if _aberto_na_sessao < 0 else _aberto_na_sessao == 1
	_aba.pressed.connect(alternar)
	AbaHud.configurar(_aba)
	_timer.timeout.connect(atualizar)
	GameState.terminal_aberto.connect(func() -> void:
		_terminal_aberto = true
		_aplicar())
	GameState.terminal_fechado.connect(func() -> void:
		_terminal_aberto = false
		_aplicar())
	_aplicar()
	atualizar.call_deferred()


func alternar() -> void:
	_aberto = not _aberto
	_aberto_na_sessao = 1 if _aberto else 0
	_aplicar()
	atualizar()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("painel_repositorio") and not (get_tree().paused and not _terminal_aberto):
		alternar()
		get_viewport().set_input_as_handled()


func _aplicar() -> void:
	_painel.visible = _aberto
	AbaHud.aplicar(_aba, _aberto, _terminal_aberto)
	_posicionar_aba.call_deferred()


## Aberto: a aba fica logo acima do painel, alinhada à direita. Recolhido: no canto inferior direito.
## (O painel cresce para cima conforme o conteúdo.)
func _posicionar_aba() -> void:
	var canto := _painel.get_parent_area_size() - _aba.size - Vector2(4, 4)
	if _aberto:
		_aba.position = Vector2(canto.x, _painel.position.y - _aba.size.y - 1)
	else:
		_aba.position = canto


## Relê o repositório (ou o modelo da fase) e reescreve as colunas.
func atualizar() -> void:
	if not _aberto or not is_inside_tree():
		return
	var mural := ModeloMural.ativo()
	var conflito := ModeloConflito.ativo()
	if mural != null:
		_mostrar_mural(mural)
	elif conflito != null:
		_mostrar_conflito(conflito)
	else:
		_mostrar_repositorio()
	_posicionar_aba.call_deferred()


func _mostrar_repositorio() -> void:
	if not GameState.git_inicializado:
		_head.text = "[color=%s]sem repositório[/color]  (git init)" % COR_APAGADO
		_pasta.text = _lista(_soltos(), COR_PASTA)
		_caixa.text = _lista([], COR_CAIXA)
		_historico.text = _lista([], COR_HIST)
		return
	GameState.sincronizar_inventario_com_git()
	var head := GameState.obter_head()
	_head.text = "[color=%s]HEAD -> %s[/color]%s" % [COR_HEAD, GameState.branch_ativa,
		"" if head.is_empty() else "  (%s)" % head]
	var outras := GameState.listar_branches().filter(func(b: String) -> bool: return b != GameState.branch_ativa)
	if not outras.is_empty():
		_head.text += "\n[color=%s]outras: %s[/color]" % [COR_APAGADO, ", ".join(outras)]
	_pasta.text = _lista(GameState.working_directory, COR_PASTA)
	_caixa.text = _lista(GameState.staging_area, COR_CAIXA)
	var linhas: Array = []
	for commit in GameState.historico().slice(0, max_historico):
		linhas.append(str(commit["mensagem"]))
	if GameState.stash_pilha.size() > 0:
		linhas.append("[color=%s]stash: %d guardado(s)[/color]" % [COR_APAGADO, GameState.stash_pilha.size()])
	_historico.text = _lista(linhas, COR_HIST)


func _mostrar_mural(mural: ModeloMural) -> void:
	_head.text = "[color=%s]HEAD -> %s[/color]  (mural)" % [COR_HEAD, GameState.branch_ativa]
	var na_pasta: Array = []
	var na_caixa: Array = []
	for nome in mural.nomes():
		if mural.modificada(nome):
			na_pasta.append(nome)
		if mural.preparada(nome):
			na_caixa.append(nome)
	_pasta.text = _lista(na_pasta, COR_PASTA)
	_caixa.text = _lista(na_caixa, COR_CAIXA)
	var linhas: Array = []
	for commit in GameState.historico().slice(0, max_historico):
		linhas.append(str(commit["mensagem"]))
	_historico.text = _lista(linhas, COR_HIST)


func _mostrar_conflito(conflito: ModeloConflito) -> void:
	var estado := conflito.estado()
	_head.text = "[color=%s]HEAD -> %s[/color]" % [COR_HEAD, GameState.branch_ativa]
	if conflito.em_merge():
		_head.text += "  [color=%s](merge com ajuste)[/color]" % COR_PASTA
	var na_pasta: Array = []
	var na_caixa: Array = []
	match estado:
		ModeloConflito.CONFLITO:
			na_pasta.append(ModeloConflito.ARQUIVO + " (conflito)")
		ModeloConflito.RESOLVIDO:
			na_pasta.append(ModeloConflito.ARQUIVO + " (resolvido)")
		ModeloConflito.PREPARADO:
			na_caixa.append(ModeloConflito.ARQUIVO)
	if conflito.porta_mesclada() and estado != ModeloConflito.CONCLUIDO:
		na_caixa.append(ModeloConflito.ARQUIVO_AUTO)
	_pasta.text = _lista(na_pasta, COR_PASTA)
	_caixa.text = _lista(na_caixa, COR_CAIXA)
	var linhas: Array = []
	for commit in GameState.historico().slice(0, max_historico):
		linhas.append(str(commit["mensagem"]))
	_historico.text = _lista(linhas, COR_HIST)


func _soltos() -> Array:
	return GameState.inventario_player.filter(func(a: String) -> bool: return a not in GameState.arquivos_ignorados)


func _lista(itens: Array, cor: String) -> String:
	if itens.is_empty():
		return "[color=%s]—[/color]" % COR_APAGADO
	var linhas: Array[String] = []
	for item in itens:
		var texto := str(item)
		if not texto.begins_with("[color"):  # nomes e mensagens vêm do jogador: escapa o BBCode
			texto = "[color=%s]%s[/color]" % [cor, texto.replace("[", "[lb]")]
		linhas.append(texto)
	return "\n".join(linhas)
