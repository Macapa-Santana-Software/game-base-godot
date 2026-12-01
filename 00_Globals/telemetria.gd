extends Node
## Telemetria para pesquisa (TCC): grava em disco LOCAL o que o aluno fez em cada fase.
## Nada é enviado pela rede. Um arquivo .json por sessão em user://telemetria/
## (no Linux: ~/.local/share/godot/app_userdata/BranchSkipper/telemetria/).
##
## Cada evento: { "t": segundos desde o início da sessão, "fase": número da fase (0 = fora de fase),
##                "tipo": String, ...dados }.
## Tipos usados pelo jogo (ver docs/TRILHA_PEDAGOGICA.md §9):
##   fase_iniciada, fase_concluida, comando, dica, previsao, etapa, morte, reinicio.
##
## Cenas de teste (res://test/) não gravam nada.

const PASTA := "user://telemetria"
const VERSAO_FORMATO := 1

## Desligue para não gravar nada (ex.: durante o desenvolvimento).
@export var ativa: bool = true
## Para testes: registra os eventos em memória (mesmo numa cena de teste), sem tocar o disco.
var somente_memoria: bool = false

var _inicio_ms: int = 0
var _caminho: String = ""
var _eventos: Array[Dictionary] = []
var _cena_atual: Node = null
var _inicio_fase_ms: int = 0
var _comando_atual: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_inicio_ms = Time.get_ticks_msec()
	var agora := Time.get_datetime_string_from_system(false, false).replace(":", "-").replace("T", "_")
	_caminho = "%s/sessao_%s.json" % [PASTA, agora]
	GameState.comando_falhou.connect(_on_comando_falhou)


func _process(_delta: float) -> void:
	# Detecta a troca de cena sem depender de quem a trocou (menu, portal, reinício, F6 no editor).
	var cena := get_tree().current_scene
	if cena == _cena_atual:
		return
	_cena_atual = cena
	if cena == null:
		return
	var numero := numero_da_fase(cena.scene_file_path)
	if numero > 0:
		_inicio_fase_ms = Time.get_ticks_msec()
		registrar("fase_iniciada", {"cena": cena.scene_file_path})


## Número da fase (1, 2, ...) de uma cena, ou 0 se a cena não é uma fase.
func numero_da_fase(caminho: String) -> int:
	return FaseManager.FASES.find(caminho) + 1


func _fase_atual() -> int:
	var cena := get_tree().current_scene
	return numero_da_fase(cena.scene_file_path) if cena != null else 0


func _gravando() -> bool:
	if somente_memoria:
		return true
	if not ativa:
		return false
	var cena := get_tree().current_scene
	return cena == null or not cena.scene_file_path.begins_with("res://test/")


## Registra um evento qualquer. `dados` é copiado para dentro do evento.
func registrar(tipo: String, dados: Dictionary = {}) -> void:
	if not _gravando():
		return
	var evento := {
		"t": snappedf((Time.get_ticks_msec() - _inicio_ms) / 1000.0, 0.01),
		"fase": _fase_atual(),
		"tipo": tipo,
	}
	evento.merge(dados)
	_eventos.append(evento)
	if not somente_memoria:
		_salvar()


## A fase atual foi concluída (portal atravessado).
func fase_concluida() -> void:
	registrar("fase_concluida", {"duracao": snappedf((Time.get_ticks_msec() - _inicio_fase_ms) / 1000.0, 0.1)})


# --- Comandos do terminal ----------------------------------------------------------------
# O interpretador chama comando_iniciado() antes de executar e comando_terminado() depois.
# Uma falha emitida pelo GameState no meio do caminho marca o comando como malsucedido.

func comando_iniciado(texto: String, comando: String) -> void:
	_comando_atual = {"texto": texto, "comando": comando, "ok": true, "motivo": ""}


func comando_terminado() -> void:
	if _comando_atual.is_empty():
		return
	registrar("comando", _comando_atual)
	_comando_atual = {}


func _on_comando_falhou(comando: String, motivo: String) -> void:
	if _comando_atual.is_empty():
		return
	_comando_atual["ok"] = false
	if str(_comando_atual["motivo"]).is_empty():
		_comando_atual["motivo"] = motivo
	if str(_comando_atual["comando"]).is_empty():
		_comando_atual["comando"] = comando


# --- Disco ---------------------------------------------------------------------------------

func _salvar() -> void:
	DirAccess.make_dir_recursive_absolute(PASTA)
	var arquivo := FileAccess.open(_caminho, FileAccess.WRITE)
	if arquivo == null:
		push_warning("Telemetria: não foi possível gravar em %s" % _caminho)
		return
	arquivo.store_string(JSON.stringify({
		"formato": VERSAO_FORMATO,
		"jogo": ProjectSettings.get_setting("application/config/name", ""),
		"inicio": Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system() - (Time.get_ticks_msec() - _inicio_ms) / 1000.0)),
		"eventos": _eventos,
	}, "\t"))


## Os eventos desta sessão (para testes e depuração).
func eventos() -> Array[Dictionary]:
	return _eventos
