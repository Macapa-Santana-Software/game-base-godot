class_name TutoraFase1 extends CanvasLayer
## A "IA" da Fase 1: personagem tutora do jogo (roteirizada, não é uma IA real).
##
## Faz três coisas, todas guiadas pelo que o jogador FEZ (sinais do GameState):
##   1. Reage no terminal a cada comando (explica o conceito na 1ª vez, resume nas seguintes).
##   2. Mantém o "Quadro da IA" na tela: próximo passo + cola dos comandos já apresentados.
##   3. Percebe dificuldade (falhas seguidas) e passa de uma pista conceitual para a resposta.
##
## Metáfora usada em todas as falas: a pasta é uma SALA (arquivos soltos no chão),
## a staging area é uma CAIXA onde se separa o que vai ser registrado, e o commit
## é uma FOTO (save point). Os termos reais do Git são sempre ditos junto da metáfora.
##
## O estado pedagógico fica em GameState.progresso_tutoria (sobrevive a recarregar a cena).

const FONTE := preload("res://Dialogo/MonospacePixel.ttf")

const COR_IA := "#51CF66"
const COR_CMD := "#FFE08A"
const COR_CONCEITO := "#9AD1FF"
const PREFIXO_TERMINAL := "[color=#51CF66][IA][/color] "
## Segunda voz (o Eidolon, que acompanha o jogador a partir da Fase 5).
const COR_EIDOLON := "#9BE7FF"
const PREFIXO_EIDOLON := "[color=#9BE7FF][EIDOLON][/color] "

const LARGURA_QUADRO := 130.0
const LARGURA_ABA := 40.0
const TOPO_QUADRO := 34.0
const DURACAO_PAINEL := 0.18
## Lembra se o quadro estava aberto ao recarregar a cena na mesma sessão (começa aberto).
static var _aberto_na_sessao: bool = true
const MARGEM := 6.0
const TAMANHO_FONTE := 6
## Falhas seguidas a partir das quais a IA deixa de dar pista e entrega o comando.
const FALHAS_PARA_AJUDA_DIRETA := 2
const DURACAO_MINIMA_BALAO := 3.5
const CARACTERES_POR_SEGUNDO := 16.0

## Nomes dos arquivos que precisam ser versionados para concluir a fase.
## Preenchido pela fase antes de entrar na árvore.
var arquivos_requeridos: Array[String] = []
## Lê os arquivos requeridos dos itens colocados no mapa (grupo de ItemColetavel) quando a fase
## não os informou. As fases que não pedem arquivos (Mural, Conflito...) desligam no Inspetor.
@export var usar_itens_do_mapa: bool = true
## Fase 1: depois de registrar tudo, o aluno lê a história com `git log` antes de o portal abrir
## (o log fecha o conceito de commit como foto). Ligado na cena da Triagem.
@export var log_no_fim: bool = false

# Nós do quadro, do balão e da aba: vivem na cena (Dialogo/Tutora/tutora.tscn), editáveis no Inspetor.
@onready var _raiz: Control = %Raiz
@onready var _painel: PanelContainer = %Painel
@onready var _aba: Button = %Aba
@onready var _selo: ColorRect = %Selo
@onready var _texto_passo: RichTextLabel = %TextoPasso
@onready var _separador_comandos: HSeparator = %SeparadorComandos
@onready var _titulo_comandos: Label = %TituloComandos
@onready var _texto_comandos: RichTextLabel = %TextoComandos
@onready var _botao_fechar: Button = %Fechar
@onready var _balao: PanelContainer = %Balao
@onready var _texto_balao: RichTextLabel = %TextoBalao
@onready var _etapa: Label = %Etapa
@onready var _botao_dica: Button = %BotaoDica
var _aberto: bool = true
var _tween_painel: Tween
var _tween_selo: Tween
var _aviso_pendente: bool = false
var _estado_anterior: String = ""
var _piscar_tween: Tween
var _balao_tween: Tween
var _terminal_aberto: bool = false

func _ready() -> void:
	layer = 1  # acima do terminal: a aba continua visível (translúcida) lá dentro
	process_mode = Node.PROCESS_MODE_ALWAYS

	_configurar_quadro()

	GameState.arquivo_coletado.connect(_on_arquivo_coletado)
	GameState.terminal_aberto.connect(_on_terminal_aberto)
	GameState.terminal_fechado.connect(_on_terminal_fechado)
	GameState.ajuda_pedida.connect(_on_ajuda_pedida)
	GameState.repositorio_inicializado.connect(_on_repositorio_inicializado)
	GameState.status_consultado.connect(_on_status_consultado)
	GameState.arquivos_preparados.connect(_on_arquivos_preparados)
	GameState.commit_realizado.connect(_on_commit_realizado)
	GameState.comando_falhou.connect(_on_comando_falhou)
	if log_no_fim:
		GameState.log_consultado.connect(_on_log_no_fim.unbind(1))

	# A tutora é um nó da cena da fase e fica pronta ANTES do script da fase: o quadro só é
	# preenchido depois que a fase inteira terminou de montar o repositório e os itens.
	_iniciar_quadro.call_deferred()

func _iniciar_quadro() -> void:
	if arquivos_requeridos.is_empty() and usar_itens_do_mapa:
		for item in get_tree().get_nodes_in_group(ItemColetavel.GRUPO_ARQUIVOS):
			arquivos_requeridos.append(item.nome_do_item)
	_atualizar_quadro()

# ---------------------------------------------------------------------------
# Estado do jogador -> etapa pedagógica
# ---------------------------------------------------------------------------

func _estado() -> String:
	var faltam := _faltam_coletar()
	var pendentes := GameState.arquivos_pendentes(arquivos_requeridos)

	if not GameState.commits.is_empty() and pendentes.is_empty():
		if log_no_fim and not GameState.progresso_tutoria.get("log_visto", false):
			return "log"
		return "concluido"
	if not GameState.staging_area.is_empty():
		return "commit"
	if not GameState.commits.is_empty():
		return "coletar_resto" if not faltam.is_empty() else "add_resto"
	if not arquivos_requeridos.is_empty() and faltam.size() == arquivos_requeridos.size():
		return "coletar"
	if not GameState.git_inicializado:
		return "init"
	if not GameState.progresso_tutoria["status_visto"]:
		return "status"
	return "add"

func _faltam_coletar() -> Array[String]:
	var faltam: Array[String] = []
	for arquivo in arquivos_requeridos:
		if not arquivo in GameState.inventario_player:
			faltam.append(arquivo)
	return faltam

# Primeiro arquivo que o jogador ainda pode adicionar (usado nos exemplos de comando)
func _arquivo_exemplo() -> String:
	if not GameState.working_directory.is_empty():
		return GameState.working_directory[0]
	var pendentes := GameState.arquivos_pendentes(arquivos_requeridos)
	if not pendentes.is_empty():
		return pendentes[0]
	return "arquivo"

# Retirada gradual do apoio: depois do 1º ciclo completo (add -> commit) a IA passa a dizer
# só o objetivo, não o comando. Volta a detalhar se o jogador errar em sequência ou pedir `git help`.
func _detalhado() -> bool:
	if GameState.progresso_tutoria["nivel_explicacao"] != "breve":
		return true
	if _nivel_dica(_estado()) >= 3:  # o aluno pediu o comando (dica de nível 3)
		return true
	return GameState.progresso_tutoria["erros_consecutivos"] >= FALHAS_PARA_AJUDA_DIRETA

# Libera os comandos um de cada vez, conforme o jogador avança (comandos novos só depois do anterior)
func _sincronizar_comandos() -> void:
	var tem_staging := not GameState.staging_area.is_empty()
	var tem_commit := not GameState.commits.is_empty()
	var liberados: Array[String] = ["init"]
	if GameState.git_inicializado:
		liberados.append("status")
	if GameState.progresso_tutoria["status_visto"] or tem_staging or tem_commit:
		liberados.append("add")
	if tem_staging or tem_commit:
		liberados.append("commit")
	if log_no_fim and _estado() in ["log", "concluido"]:
		liberados.append("log")
	var mudou := not GameState.liberacao_progressiva or liberados != GameState.comandos_liberados
	GameState.liberacao_progressiva = true
	GameState.comandos_liberados = liberados
	if mudou:
		GameState.comandos_atualizados.emit()

# true só na primeira vez que a chave é consultada (marca como explicada)
func _primeira_vez(chave: String) -> bool:
	var explicados: Dictionary = GameState.progresso_tutoria["explicados"]
	if explicados.has(chave):
		return false
	explicados[chave] = true
	return true

# ---------------------------------------------------------------------------
# Auxílios pedagógicos (docs/TRILHA_PEDAGOGICA.md §5 e §7)
#   * etapa "você faz": estados que repetem o que já foi visto; o quadro mostra só o objetivo
#     e todos os comandos da fase ficam liberados (escolher o comando é a habilidade);
#   * dicas em três níveis: 1 = objetivo, 2 = conceito, 3 = o comando exato;
#   * previsão: antes do primeiro uso de um comando-chave, "o que vai acontecer?";
#   * tempo parado: depois de um tempo sem avançar, a IA lembra que dá para pedir dica.
# As subclasses só preenchem os dados: _estados_voce_faz(), _objetivo(), _conceito_da_etapa()
# e _previsoes(). Os mecanismos ficam aqui.
# ---------------------------------------------------------------------------

## Segundos no mesmo estado (jogando ou no terminal) até a IA sugerir uma dica.
@export var segundos_para_sugerir_dica: float = 60.0
var _tempo_parado: float = 0.0
var _sugeriu_dica: bool = false
var _previsao_aberta: bool = false

## Estados da fase que são "você faz". Padrão (Fase 1): depois do primeiro commit, registrar os
## arquivos que faltam é repetir o ciclo que o aluno acabou de aprender.
func _estados_voce_faz() -> Array[String]:
	if GameState.commits.is_empty():
		return []
	return ["coletar_resto", "add_resto", "commit"]

func _voce_faz() -> bool:
	return _estado() in _estados_voce_faz()

## No "você faz" as falas dão só o objetivo, a menos que o comando seja pedido (nível 3 ou ajuda forçada).
func _so_objetivo(estado: String, forcar_comando: bool) -> bool:
	return not forcar_comando and estado in _estados_voce_faz() and _nivel_dica(estado) < 3

## Nível 1 da dica (e o texto do quadro no "você faz"): O QUE fazer, sem dizer o comando.
func _objetivo(estado: String) -> String:
	match estado:
		"coletar_resto":
			return "Registre os arquivos que faltam (%s). Você já sabe o caminho." % _lista(_faltam_coletar())
		"add_resto":
			return "Há arquivos novos na sala. Faça o Git registrá-los, do jeito que você acabou de aprender."
		"commit":
			return "A caixa está pronta. Falta o registro."
		"log":
			return "Tudo registrado. Agora olhe a história que você construiu."
	return _texto_do_quadro(estado)

## Nível 2 da dica: o CONCEITO por trás do passo ("" = pula direto para o nível 3).
func _conceito_da_etapa(estado: String) -> String:
	match estado:
		"init":
			return "Antes de registrar qualquer coisa, a pasta precisa virar um %s: o caderno onde o Git guarda a história." % _conceito("repositório")
		"status":
			return "Antes de agir, olhe: o Git separa o que está solto na sala (%s) do que já está na caixa." % _conceito("untracked")
		"add", "add_resto", "coletar_resto":
			return "O Git só registra o que está na %s. Primeiro os arquivos vão para a caixa; só depois vem a foto." % _conceito("caixa (staging area)")
		"commit":
			return "O %s tira uma foto de TUDO que está na caixa e guarda no histórico, com uma mensagem." % _conceito("commit")
		"log":
			return "Cada commit é um marco no histórico. Há um comando que lê esses marcos, do mais novo ao mais antigo."
	return ""

## Perguntas de previsão, por estado: { estado: { pergunta, opcoes: [3], correta: int, explicacao } }.
## São feitas uma vez, com o terminal aberto, ANTES de o aluno rodar o comando daquele estado.
func _previsoes() -> Dictionary:
	return {
		"add": {
			"pergunta": "Você vai rodar git add num arquivo solto. O que acontece com ele?",
			"opcoes": ["Ele é registrado para sempre no histórico.", "Ele vai para a caixa (staging area) e espera o commit.", "Ele é apagado da sala."],
			"correta": 1,
			"explicacao": "O add só SEPARA o arquivo na caixa. O registro de verdade é o commit.",
		},
		"commit": {
			"pergunta": "A caixa tem arquivos. O que o git commit vai fazer?",
			"opcoes": ["Tirar uma foto do que está na caixa e esvaziá-la.", "Apagar os arquivos da sala.", "Registrar todos os arquivos da sala, até os soltos."],
			"correta": 0,
			"explicacao": "O commit fotografa SÓ o que está na caixa. Os arquivos continuam na sala.",
		},
	}

func _nivel_dica(estado: String) -> int:
	var niveis: Dictionary = GameState.progresso_tutoria.get("dicas_nivel", {})
	return int(niveis.get(estado, 0))

## Pede a próxima dica do estado atual (1 → 2 → 3). Chamado pela tecla H, pelo botão do quadro e por `git help`.
func pedir_dica(gatilho: String = "pedido") -> void:
	var estado := _estado()
	if estado == "concluido":
		return
	var tutoria := GameState.progresso_tutoria
	if not tutoria.has("dicas_nivel"):
		tutoria["dicas_nivel"] = {}
	# O nível 1 (o objetivo) já está sempre à vista no quadro: a primeira dica pedida é o conceito.
	var nivel := clampi(_nivel_dica(estado) + 1, 2, 3)
	var texto := _texto_da_dica(estado, nivel)
	if nivel == 2 and texto.is_empty():
		nivel = 3
		texto = _texto_da_dica(estado, 3)
	tutoria["dicas_nivel"][estado] = nivel
	tutoria["dicas_usadas"] += 1
	_tempo_parado = 0.0
	Telemetria.registrar("dica", {"nivel": nivel, "gatilho": gatilho, "etapa": estado})
	var linha := "[color=%s]Dica %d/3:[/color] %s" % [COR_CMD, nivel, texto]
	if _terminal_aberto:
		_falar([linha])
	else:
		_dizer("Dica %d/3: %s" % [nivel, texto])
	_atualizar_quadro()

func _texto_da_dica(estado: String, nivel: int) -> String:
	match nivel:
		1:
			return _objetivo(estado)
		2:
			return _conceito_da_etapa(estado)
	return _proximo_passo_terminal(estado, true)

## No "você faz" ficam liberados todos os comandos da fase que o aluno JÁ CONHECE (das fases anteriores
## da trilha ou já apresentados nesta): escolher o comando faz parte do desafio. Os que a IA ainda vai
## apresentar continuam guardados.
func _liberar_comandos_da_fase() -> void:
	var ui = get_tree().get_first_node_in_group("terminal_ui")
	if ui == null or ui.config == null:
		return
	var conhecidos: Array = FaseManager.comandos_conhecidos_antes() + GameState.progresso_tutoria.get("comandos_vistos", [])
	var mudou := false
	for comando in ui.config.comandos:
		if comando in conhecidos and comando not in GameState.comandos_liberados:
			GameState.comandos_liberados.append(comando)
			mudou = true
	if mudou:
		GameState.comandos_atualizados.emit()

## Telemetria: registra cada etapa pedagógica nova (estado e se é "você faz") uma vez por fase.
func _registrar_etapa(estado: String, voce_faz: bool) -> void:
	var vistas: Dictionary = GameState.progresso_tutoria.get("etapas_registradas", {})
	if vistas.has(estado):
		return
	vistas[estado] = true
	GameState.progresso_tutoria["etapas_registradas"] = vistas
	Telemetria.registrar("etapa", {"etapa": estado, "voce_faz": voce_faz})

## Previsão: pergunta uma vez por estado, com o terminal aberto, antes do comando daquele estado.
func _tentar_previsao(estado: String) -> void:
	if not _terminal_aberto or _previsao_aberta or estado != _estado():
		return
	var dados: Dictionary = _previsoes().get(estado, {})
	if dados.is_empty():
		return
	var feitas: Dictionary = GameState.progresso_tutoria.get("previsoes_feitas", {})
	if feitas.has(estado):
		return
	var widget := get_tree().get_first_node_in_group(PerguntaPrevisao.GRUPO) as PerguntaPrevisao
	if widget == null:
		return
	feitas[estado] = true
	GameState.progresso_tutoria["previsoes_feitas"] = feitas
	_previsao_aberta = true
	var no_termo := dados.duplicate(true)
	no_termo["pergunta"] = _termos(str(dados["pergunta"]))
	no_termo["opcoes"] = (dados["opcoes"] as Array).map(func(o: Variant) -> String: return _termos(str(o)))
	no_termo["explicacao"] = _termos(str(dados.get("explicacao", "")))
	widget.perguntar(no_termo)
	var resposta: Array = await widget.respondida
	_previsao_aberta = false
	Telemetria.registrar("previsao", {"etapa": estado, "pergunta": dados["pergunta"],
		"escolha": resposta[0], "acertou": resposta[1]})
	_falar(["Vamos conferir na prática. Rode o comando e veja se a sua previsão se confirma."])

func _process(delta: float) -> void:
	# Conta o tempo sem avançar só quando o aluno pode agir (jogando ou com o terminal aberto).
	if _sugeriu_dica or _previsao_aberta or (get_tree().paused and not _terminal_aberto):
		return
	_tempo_parado += delta
	if _tempo_parado < segundos_para_sugerir_dica or _estado() == "concluido":
		return
	_sugeriu_dica = true
	Telemetria.registrar("sugestao_dica", {"etapa": _estado()})
	if _terminal_aberto:
		_falar(["Travou? Sem problema: %s (ou o botão no quadro) dá uma dica, um nível de cada vez." % _cmd("git help")])
	else:
		_dizer("Travou? Aperte H para uma dica, um nível de cada vez.")

# ---------------------------------------------------------------------------
# A metáfora que se retira (docs/TRILHA_PEDAGOGICA.md §7)
#   Fases 1 a 5: a metáfora vem junto do termo real ("caixa (staging area)"), como as falas já fazem.
#   A partir da Fase 6: só o termo real. O filtro vale para tudo que a IA diz (terminal, balão, quadro).
# ---------------------------------------------------------------------------

## Fase a partir da qual a IA usa só os termos reais do Git.
const FASE_SO_TERMO_REAL := 6

static var _re_caixa_com_termo: RegEx
static var _re_caixa: RegEx

func _termos(texto: String) -> String:
	var cena := get_tree().current_scene if is_inside_tree() else null
	var numero := FaseManager.FASES.find(cena.scene_file_path) + 1 if cena else 0
	if numero < FASE_SO_TERMO_REAL:
		return texto
	return so_termo_real(texto)

## Troca a metáfora da caixa pelo termo real ("caixa (staging area)" e "caixa" viram "staging area").
static func so_termo_real(texto: String) -> String:
	if _re_caixa_com_termo == null:
		# "caixa (staging area)", com ou sem a cor de conceito em volta do termo
		_re_caixa_com_termo = RegEx.create_from_string("[Cc]aixa \\((\\[color=[^\\]]+\\])?staging area(\\[/color\\])?\\)")
		_re_caixa = RegEx.create_from_string("\\b[Cc]aixa\\b")
	texto = _re_caixa_com_termo.sub(texto, "$1staging area$2", true)
	return _re_caixa.sub(texto, "staging area", true)

# ---------------------------------------------------------------------------
# Formatação
# ---------------------------------------------------------------------------

func _cmd(texto: String) -> String:
	return "[color=%s]%s[/color]" % [COR_CMD, texto]

func _conceito(texto: String) -> String:
	return "[color=%s]%s[/color]" % [COR_CONCEITO, texto]

func _lista(nomes: Array) -> String:
	var itens: Array[String] = []
	for nome in nomes:
		itens.append(_cmd(str(nome)))
	return ", ".join(itens)

# ---------------------------------------------------------------------------
# Fala no terminal
# ---------------------------------------------------------------------------

# Adia a escrita para depois que o terminal imprimir a saída do próprio comando
func _falar(linhas: Array, prefixo: String = PREFIXO_TERMINAL) -> void:
	_tempo_parado = 0.0  # a IA respondeu a algo que o aluno fez: ele não está parado
	_escrever_no_terminal.bind(linhas, prefixo).call_deferred()

## Último lote falado e o tamanho do histórico logo depois dele. O histórico do terminal não se apaga
## ao fechar: se o jogador reabre sem ter feito nada, repetir a mesma fala só duplicaria o texto.
var _ultimo_lote: Array = []
var _tamanho_apos_lote: int = -1

func _escrever_no_terminal(linhas: Array, prefixo: String = PREFIXO_TERMINAL) -> void:
	var ui = get_tree().get_first_node_in_group("terminal_ui")
	if ui == null:
		return
	var novas: Array = linhas
	var acumulado: Array = linhas.duplicate()
	if ui.historico.get_total_character_count() == _tamanho_apos_lote:
		# Nada foi escrito desde a última fala da IA: não repete o que ela já disse.
		novas = linhas.filter(func(l: Variant) -> bool: return not _ultimo_lote.has(l))
		acumulado = _ultimo_lote + novas
	for linha in novas:
		ui.escrever_no_terminal(prefixo + _termos(str(linha)))
	_ultimo_lote = acumulado
	_tamanho_apos_lote = ui.historico.get_total_character_count()

# Frase curta com o próximo passo, no formato de fala do terminal
func _proximo_passo_terminal(estado: String, forcar_comando: bool = false) -> String:
	if _so_objetivo(estado, forcar_comando):
		return _objetivo(estado)
	var faltam := _faltam_coletar()
	var detalhado := forcar_comando or _detalhado()
	match estado:
		"coletar":
			return "Ainda não há nada para registrar: faltam os arquivos %s. Pegue-os no mapa e volte aqui (T)." % _lista(faltam)
		"init":
			return "Para começar, digite %s." % _cmd("git init")
		"status":
			return "Agora olhe a sala: digite %s." % _cmd("git status")
		"add":
			return "Separe um arquivo na caixa: %s." % _cmd("git add " + _arquivo_exemplo())
		"commit":
			if not detalhado:
				return "A caixa está pronta. Lembra como se tira a foto?"
			return "Hora de tirar a foto: %s." % _cmd("git commit -m \"minha mensagem\"")
		"coletar_resto":
			if not detalhado:
				return "Ainda faltam os arquivos %s. Pegue-os no mapa e repita o ciclo que você já conhece." % _lista(faltam)
			return "Ainda faltam os arquivos %s. Pegue-os no mapa, volte aqui e repita %s e %s." % [_lista(faltam), _cmd("git add"), _cmd("git commit")]
		"add_resto":
			if not detalhado:
				return "Há arquivos novos na sala. Você já sabe o que fazer: separe-os na caixa e registre. (Em dúvida, %s.)" % _cmd("git help")
			return "Há arquivos novos na sala. Repita o ciclo: %s e depois %s." % [_cmd("git add ."), _cmd("git commit -m \"mensagem\"")]
		"log":
			return "Tudo registrado! Antes de sair, olhe a história que você construiu: %s." % _cmd("git log")
		"concluido":
			return "Tudo registrado! Saia do terminal e vá até o portal de saída (ele acendeu)."
	return ""

# ---------------------------------------------------------------------------
# Reações aos eventos do jogo
# ---------------------------------------------------------------------------

func _on_arquivo_coletado(nome: String) -> void:
	_atualizar_quadro()
	# Itens que não fazem parte do repositório (ex.: a chave) não geram fala da IA
	if not nome in arquivos_requeridos:
		return

	var faltam := _faltam_coletar()
	if faltam.is_empty():
		if GameState.commits.is_empty():
			_dizer("Achou todos os arquivos! Agora vá até o Obelisco de Dados e aperte T.")
		else:
			_dizer("Achou o %s! Leve-o ao terminal (T) para registrá-lo." % _cmd(nome))
	else:
		_dizer("Achou o %s! Ainda falta: %s." % [_cmd(nome), _lista(faltam)])

func _on_terminal_aberto() -> void:
	_terminal_aberto = true
	if _balao_tween:
		_balao_tween.kill()
	_balao.hide()

	var linhas: Array = []
	if _primeira_vez("terminal"):
		linhas.append("Este é o terminal: é por aqui que a gente \"conversa\" com o Git, digitando comandos.")
		linhas.append("Ele funciona como um caderno que guarda o histórico do projeto. Vamos preenchê-lo juntos, um passo de cada vez.")
	linhas.append(_proximo_passo_terminal(_estado()))
	_falar(linhas)
	_atualizar_quadro()

# Ao sair do terminal a fala não pausa nada: um balão curto lembra do próximo passo
func _on_terminal_fechado() -> void:
	_terminal_aberto = false
	_dizer(_texto_balao_para(_estado()))

# `git help`: conta como dica pedida e a IA devolve o próximo passo com o comando completo
func _on_ajuda_pedida() -> void:
	pedir_dica("git help")

func _on_repositorio_inicializado() -> void:
	GameState.progresso_tutoria["erros_consecutivos"] = 0
	_falar([
		"Boa! O %s criou o %s: o caderno de registros desta pasta. Daqui em diante o Git passa a observar o que acontece aqui." % [_cmd("git init"), _conceito("repositório")],
		"Mas ele ainda não registrou nada. Para ver como está a sala, digite %s." % _cmd("git status"),
	])
	_atualizar_quadro()

func _on_status_consultado(tinha_staging: bool, tinha_nao_rastreados: bool) -> void:
	GameState.progresso_tutoria["erros_consecutivos"] = 0
	GameState.progresso_tutoria["status_visto"] = true
	var primeira := _primeira_vez("status")
	var linhas: Array = []

	if tinha_nao_rastreados and not tinha_staging:
		if primeira:
			linhas.append("O %s é o seu olhar sobre a sala. Em vermelho estão os arquivos %s: eles estão na pasta, mas o Git ainda não sabe deles." % [_cmd("git status"), _conceito("não rastreados (untracked)")])
			linhas.append("Para o Git registrá-los, primeiro separe-os numa caixa chamada %s: %s." % [_conceito("staging area"), _cmd("git add " + _arquivo_exemplo())])
		else:
			linhas.append("Em vermelho: arquivos não rastreados. Separe-os com %s." % _cmd("git add " + _arquivo_exemplo()))
	elif tinha_staging:
		if primeira:
			linhas.append("Em verde, em \"prontas para o commit\", estão os arquivos que já estão na caixa (%s)." % _conceito("staging area"))
		if tinha_nao_rastreados:
			linhas.append("Ainda há arquivos em vermelho, fora da caixa. Adicione-os também, ou registre só o que já está pronto.")
		linhas.append("Quando a caixa estiver como você quer, tire a foto: %s." % _cmd("git commit -m \"mensagem\""))
	else:
		if GameState.commits.is_empty():
			linhas.append("Não há nada para registrar: a sala está vazia. O terminal só enxerga arquivos que você já coletou no mapa. Pegue-os e volte aqui.")
		else:
			linhas.append("%s: tudo o que o Git acompanha já está registrado. É assim que a sala deve ficar no fim." % _conceito("working tree limpa"))
			var proxima := _proximo_passo_terminal(_estado())
			if not proxima.is_empty():
				linhas.append(proxima)

	_falar(linhas)
	_atualizar_quadro()

func _on_arquivos_preparados(nomes: Array[String]) -> void:
	GameState.progresso_tutoria["erros_consecutivos"] = 0
	var linhas: Array = []
	if _primeira_vez("add"):
		linhas.append("Feito! %s agora está na %s: a caixa onde você separa o que vai entrar no próximo registro." % [_lista(nomes), _conceito("staging area")])
		linhas.append("Rode %s de novo: o que estava em vermelho agora aparece em verde." % _cmd("git status"))
	else:
		linhas.append("Na caixa: %s." % _lista(nomes))

	if not GameState.working_directory.is_empty():
		linhas.append("Ainda restam fora da caixa: %s. Adicione-os também, ou use %s para todos de uma vez." % [_lista(GameState.working_directory), _cmd("git add .")])
	else:
		linhas.append("Quando estiver pronto, tire a foto: %s." % _cmd("git commit -m \"mensagem\""))

	_falar(linhas)
	_atualizar_quadro()

func _on_commit_realizado(info: Dictionary) -> void:
	GameState.progresso_tutoria["erros_consecutivos"] = 0
	var arquivos: Array = info.get("arquivos", [])
	var linhas: Array = []

	if _primeira_vez("commit"):
		linhas.append("Pronto! Você tirou a foto: o %s é um save point permanente com os arquivos que estavam na caixa (%s)." % [_conceito("commit"), _lista(arquivos)])
		linhas.append("A mensagem \"%s\" diz o que essa foto guarda. Mensagens claras ajudam a lembrar, mais tarde, por que o registro foi feito." % str(info.get("mensagem", "")).replace("[", "[lb]"))
	else:
		linhas.append("Novo save point criado com %s." % _lista(arquivos))

	var pendentes := GameState.arquivos_pendentes(arquivos_requeridos)
	if pendentes.is_empty() and _estado() == "log":
		linhas.append("Todos os arquivos estão registrados: a sala está consertada!")
		linhas.append(_proximo_passo_terminal("log", true))
	elif pendentes.is_empty():
		linhas.append("Todos os arquivos estão registrados: a sala está consertada! A saída foi liberada. Saia do terminal (Esc) e vá até ela.")
	else:
		linhas.append("Mas a saída só abre quando TODOS os arquivos estiverem registrados. Faltam: %s." % _lista(pendentes))
		linhas.append(_proximo_passo_terminal(_estado()))

	# Primeiro ciclo completo: a partir daqui a IA retira o apoio e fala só o objetivo
	GameState.progresso_tutoria["nivel_explicacao"] = "breve"

	_falar(linhas)
	_atualizar_quadro()

## Fase 1: o `git log` final. Cada foto aparece com a sua mensagem, da mais nova para a mais antiga.
func _on_log_no_fim() -> void:
	var tutoria := GameState.progresso_tutoria
	tutoria["erros_consecutivos"] = 0
	var primeira: bool = not tutoria.get("log_visto", false)
	tutoria["log_visto"] = true
	if primeira:
		_falar([
			"Essa é a sua história: cada %s é uma foto, com a mensagem que você escreveu, da mais nova para a mais antiga." % _conceito("commit"),
			"Ela fica guardada para sempre. É por isso que mensagens claras importam. A saída foi liberada!",
		])
	_atualizar_quadro()

func _on_comando_falhou(comando: String, motivo: String) -> void:
	var tutoria := GameState.progresso_tutoria
	tutoria["erros_consecutivos"] += 1

	var linhas: Array = [_explicar_falha(comando, motivo)]

	if motivo == GameState.FALHA_COMANDO_BLOQUEADO:
		# Não é erro de compreensão: o comando só ainda não foi apresentado. Redireciona direto.
		linhas.append(_proximo_passo_terminal(_estado(), true))
		tutoria["erros_consecutivos"] = 0
	elif tutoria["erros_consecutivos"] >= FALHAS_PARA_AJUDA_DIRETA:
		# Andaime: 1ª falha = só a explicação do erro; a partir da 2ª seguida, a dica sobe um nível
		# por vez (objetivo -> conceito -> comando), como se o aluno tivesse pedido.
		tutoria["ajudas_automaticas"] += 1
		_falar(linhas)
		pedir_dica("erro")
		return

	_falar(linhas)
	_atualizar_quadro()

func _explicar_falha(comando: String, motivo: String) -> String:
	# if/elif em vez de match: as constantes FALHA_* vêm do autoload, que não vale como padrão de match
	if motivo == GameState.FALHA_SEM_REPOSITORIO:
		return "O Git ainda não está acompanhando esta pasta. Antes de qualquer outro comando, ele precisa ser iniciado."
	if motivo == GameState.FALHA_ARQUIVO_INEXISTENTE:
		return "Esse nome não está entre os arquivos soltos da sala. O %s lista os nomes certos (e só mostra o que você já coletou no mapa)." % _cmd("git status")
	if motivo == GameState.FALHA_JA_NA_STAGING:
		return "Esse arquivo já está na caixa (staging area). Use %s para ver o que ainda falta." % _cmd("git status")
	if motivo == GameState.FALHA_JA_VERSIONADO:
		return "Esse arquivo já foi registrado num commit. O Git só pede um novo %s se ele mudar ou se aparecerem arquivos novos." % _cmd("git add")
	if motivo == GameState.FALHA_NADA_PARA_ADICIONAR:
		return "Não há arquivos soltos para adicionar: tudo o que você coletou já está na caixa ou já foi registrado. Confira com %s." % _cmd("git status")
	if motivo == GameState.FALHA_STAGING_VAZIA:
		return "O commit tira a foto só do que está na caixa (staging area), e ela está vazia. Primeiro separe arquivos com %s." % _cmd("git add")
	if motivo == GameState.FALHA_USO_INCORRETO:
		if comando == "add":
			return "O %s precisa saber o que separar: o nome do arquivo (ou um ponto, para todos)." % _cmd("git add")
		if comando == "commit":
			return "O %s precisa de uma mensagem entre aspas dizendo o que a foto guarda: %s." % [_cmd("git commit"), _cmd("-m \"texto\"")]
		return "Esse comando precisa de mais informações. Veja o exemplo no quadro."
	if motivo == GameState.FALHA_COMANDO_BLOQUEADO:
		return "Calma, o %s ainda não entrou na história. Um passo de cada vez para ficar bem entendido." % _cmd("git " + comando)
	if motivo == GameState.FALHA_COMANDO_INDISPONIVEL:
		return "Esse comando existe no Git, mas ainda não é hora dele. Foque nos passos do quadro."
	if motivo == GameState.FALHA_COMANDO_INEXISTENTE:
		return "Não reconheci esse comando. Veja no quadro os que já usamos."
	if motivo == GameState.FALHA_NAO_E_GIT:
		return "Aqui só funcionam comandos do Git, e todos começam com a palavra %s." % _cmd("git")
	return "Algo não saiu como esperado. Veja o quadro para o próximo passo."

# ---------------------------------------------------------------------------
# Quadro da IA (HUD)
# ---------------------------------------------------------------------------

func _configurar_quadro() -> void:
	get_viewport().size_changed.connect(_ajustar_raiz)
	_aberto = _aberto_na_sessao
	_aba.pressed.connect(alternar_quadro)
	AbaHud.configurar(_aba)
	_botao_fechar.pressed.connect(func() -> void:
		if _aberto:
			alternar_quadro())
	_botao_dica.pressed.connect(pedir_dica.bind("botao"))
	# Adiado: só depois que _on_terminal_aberto/_fechado atualizaram _terminal_aberto
	GameState.terminal_aberto.connect(_reaplicar_aba, CONNECT_DEFERRED)
	GameState.terminal_fechado.connect(_reaplicar_aba, CONNECT_DEFERRED)
	_ajustar_raiz()
	_reaplicar_aba()
	_reposicionar()


## Abre/recolhe o quadro da IA (aba "IA" ou tecla I). Recolhido, a aba fica translúcida.
func alternar_quadro() -> void:
	_aberto = not _aberto
	_aberto_na_sessao = _aberto
	if _aberto:
		_aviso_pendente = false
	_aplicar_posicao(true)
	_atualizar_selo()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pedir_dica") and not (get_tree().paused and not _terminal_aberto):
		pedir_dica("tecla H")
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_I:
		if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
			return
		# Diálogo/menu pausam a árvore: o quadro fica quieto. O terminal também pausa, mas ali ele ajuda.
		if get_tree().paused and not _terminal_aberto:
			return
		alternar_quadro()
		get_viewport().set_input_as_handled()


func _aplicar_posicao(animar: bool) -> void:
	if _painel == null or _aba == null:
		return
	var vw := _raiz.size.x
	var x_painel := vw - LARGURA_QUADRO - MARGEM if _aberto else vw + 4.0
	var x_aba := x_painel - LARGURA_ABA if _aberto else vw - LARGURA_ABA
	_aba.position.y = TOPO_QUADRO
	if _tween_painel:
		_tween_painel.kill()
	if not animar:
		_painel.position.x = x_painel
		_aba.position.x = x_aba
		return
	_tween_painel = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween_painel.tween_property(_painel, "position:x", x_painel, DURACAO_PAINEL)
	_tween_painel.tween_property(_aba, "position:x", x_aba, DURACAO_PAINEL)
	_reaplicar_aba()


## Aviso na aba quando o próximo passo muda com o quadro recolhido.
func _atualizar_selo() -> void:
	_selo.visible = _aviso_pendente and not _aberto
	if _tween_selo:
		_tween_selo.kill()
	_selo.modulate.a = 1.0
	if _selo.visible:
		_tween_selo = create_tween().set_loops()
		_tween_selo.tween_property(_selo, "modulate:a", 0.25, 0.6)
		_tween_selo.tween_property(_selo, "modulate:a", 1.0, 0.6)
	_reaplicar_aba()


## A aba fica translúcida com o quadro recolhido (e mais ainda dentro do terminal).
func _reaplicar_aba() -> void:
	AbaHud.aplicar(_aba, _aberto, _terminal_aberto, _selo != null and _selo.visible)

func _dizer(texto: String) -> void:
	_dizer_como("IA", COR_IA, texto)

## Balão de fala de qualquer voz (IA, Eidolon...), na cor dela.
func _dizer_como(quem: String, cor: String, texto: String) -> void:
	# Com o terminal aberto, a fala vai para o histórico do terminal (não para o balão)
	if _terminal_aberto or texto.is_empty():
		return
	_texto_balao.text = "[color=%s]%s:[/color] %s" % [cor, quem, _termos(texto)]
	_balao.modulate.a = 1.0
	_balao.show()
	if _balao_tween:
		_balao_tween.kill()
	_balao_tween = create_tween()
	_balao_tween.tween_interval(maxf(DURACAO_MINIMA_BALAO, texto.length() / CARACTERES_POR_SEGUNDO))
	_balao_tween.tween_property(_balao, "modulate:a", 0.0, 0.5)
	_balao_tween.tween_callback(_balao.hide)

## Uma conversa entre vozes: cada fala é { "quem": "IA" | "Eidolon", "texto": "..." }.
## Com o terminal aberto, tudo vai de uma vez para o histórico dele; fora, em balões espaçados.
func _conversar(falas: Array, intervalo: float = 4.5) -> void:
	if _terminal_aberto:
		for fala in falas:
			var eidolon: bool = str(fala["quem"]) == "Eidolon"
			_falar([str(fala["texto"])], PREFIXO_EIDOLON if eidolon else PREFIXO_TERMINAL)
		return
	for i in range(falas.size()):
		var fala: Dictionary = falas[i]
		var cor := COR_EIDOLON if str(fala["quem"]) == "Eidolon" else COR_IA
		if i == 0:
			_dizer_como(str(fala["quem"]), cor, str(fala["texto"]))
		else:
			get_tree().create_timer(intervalo * float(i)).timeout.connect(_dizer_como.bind(str(fala["quem"]), cor, str(fala["texto"])))

func _texto_balao_para(estado: String) -> String:
	match estado:
		"coletar":
			return "Pegue os arquivos soltos pela sala. Faltam: %s." % _lista(_faltam_coletar())
		"coletar_resto":
			return "Faltam arquivos: %s. Pegue-os no mapa." % _lista(_faltam_coletar())
		"concluido":
			return "Saída liberada! Vá até o portal de saída, que acendeu."
	return "O próximo passo está no quadro. Volte ao Obelisco (T) quando quiser."

# O Control raiz ocupa a tela inteira (âncoras na cena); só reposiciona o quadro.
func _ajustar_raiz() -> void:
	_aplicar_posicao(false)

# O quadro fica no canto superior direito; ao mudar o texto ele recalcula a altura
func _reposicionar() -> void:
	_painel.reset_size()
	_aplicar_posicao(false)

func _atualizar_quadro() -> void:
	_sincronizar_comandos()
	var vistos: Array = GameState.progresso_tutoria.get("comandos_vistos", [])
	for comando in GameState.comandos_liberados:
		if comando not in vistos:
			vistos.append(comando)
	GameState.progresso_tutoria["comandos_vistos"] = vistos
	var estado := _estado()
	var voce_faz := _voce_faz()
	if voce_faz:
		_liberar_comandos_da_fase()
	# "Você faz": o quadro mostra só o objetivo, até o aluno pedir a dica de nível 3.
	var sem_passo := voce_faz and _nivel_dica(estado) < 3
	_etapa.visible = sem_passo
	_texto_passo.text = _termos(_objetivo(estado) if sem_passo else _texto_do_quadro(estado))
	_botao_dica.visible = estado != "concluido"
	_registrar_etapa(estado, voce_faz)

	var comandos := _comandos_revelados(estado)
	var tem_comandos := not comandos.is_empty()
	_separador_comandos.visible = tem_comandos
	_titulo_comandos.visible = tem_comandos
	_texto_comandos.visible = tem_comandos
	_texto_comandos.text = "\n".join(comandos)

	if _estado_anterior != "" and estado != _estado_anterior:
		_piscar()
	if estado != _estado_anterior:
		_tempo_parado = 0.0
		_sugeriu_dica = false
	_estado_anterior = estado
	_tentar_previsao.call_deferred(estado)
	_reposicionar.call_deferred()

func _texto_do_quadro(estado: String) -> String:
	var faltam := _faltam_coletar()
	var pendentes := GameState.arquivos_pendentes(arquivos_requeridos)
	match estado:
		"coletar":
			return "Colete os arquivos soltos pela sala:\n%s\nDepois aperte T perto do Obelisco de Dados." % _lista(faltam)
		"init":
			var texto := "Vá ao terminal (T) e digite:\n%s\nEle abre o caderno de registros." % _cmd("git init")
			if not faltam.is_empty():
				texto += "\n(Ainda faltam: %s)" % _lista(faltam)
			return texto
		"status":
			return "Veja como está a sala:\n%s" % _cmd("git status")
		"add":
			return "Separe um arquivo na caixa:\n%s\nOu %s para todos." % [_cmd("git add " + _arquivo_exemplo()), _cmd("git add .")]
		"commit":
			if not _detalhado():
				return "A caixa está pronta.\nFalta tirar a foto."
			return "Tire a foto (save point):\n%s" % _cmd("git commit -m \"mensagem\"")
		"coletar_resto":
			if not _detalhado():
				return "Faltam arquivos: %s\nPegue-os e repita o ciclo." % _lista(faltam)
			return "Faltam arquivos: %s\nPegue-os e repita add + commit." % _lista(faltam)
		"add_resto":
			if not _detalhado():
				return "Há arquivos novos: %s\nRegistre-os no terminal. (git help ajuda)" % _lista(pendentes)
			return "Há arquivos novos: %s\nNo terminal: %s e %s." % [_lista(pendentes), _cmd("git add ."), _cmd("git commit")]
		"log":
			return "Tudo registrado!\nVeja a história:\n%s" % _cmd("git log")
		"concluido":
			return "Tudo registrado!\nVá até o portal de saída, que acendeu."
	return ""

# Cola dos comandos: só os que já foram liberados (menos para memorizar)
func _comandos_revelados(estado: String) -> Array[String]:
	var linhas: Array[String] = []
	if "init" in GameState.comandos_liberados and estado != "coletar":
		linhas.append("%s: abre o caderno" % _cmd("git init"))
	if "status" in GameState.comandos_liberados:
		linhas.append("%s: mostra a sala e a caixa" % _cmd("git status"))
	if "add" in GameState.comandos_liberados:
		linhas.append("%s: põe na caixa" % _cmd("git add nome"))
	if "commit" in GameState.comandos_liberados:
		linhas.append("%s: tira a foto" % _cmd("git commit -m \"msg\""))
	if "log" in GameState.comandos_liberados:
		linhas.append("%s: mostra as fotos" % _cmd("git log"))
	if not linhas.is_empty():
		linhas.append("%s: lista os comandos" % _cmd("git help"))
	return linhas

func _piscar() -> void:
	if _piscar_tween:
		_piscar_tween.kill()
	if not _aberto:
		# Recolhido: em vez de piscar o quadro, a aba chama a atenção
		_aviso_pendente = true
		_atualizar_selo()
		return
	_painel.modulate = Color(1.7, 1.7, 1.0)
	_piscar_tween = create_tween()
	_piscar_tween.tween_property(_painel, "modulate", Color.WHITE, 0.6)
