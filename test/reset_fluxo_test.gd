extends Node
## Teste da Fase 7 ("A Câmara do Reset": reset e reflog): joga a fase inteira pelo INTERPRETADOR do
## terminal, com os erros típicos no meio (reset --hard que destrói a planta, --soft no lugar do --hard)
## e a Purga: um reset --hard que não foi do jogador, desfeito com git reflog. Rode a cena (F6) e leia o Output; o
## resultado também vai para %TEMP%/fase7_fluxo_teste.txt. Sai com código 1 se algo falhar.

const ARQUIVO_SAIDA := "fase7_fluxo_teste.txt"

var _falhas: int = 0
var _total: int = 0
var _saida: FileAccess


func _log(linha: String) -> void:
	print(linha)
	if _saida:
		_saida.store_line(linha)
		_saida.flush()


func _ok(condicao: bool, descricao: String) -> void:
	_total += 1
	if condicao:
		_log("  OK     " + descricao)
	else:
		_falhas += 1
		_log("  FALHA  " + descricao)


func _ready() -> void:
	var pasta := OS.get_environment("TEMP") if OS.get_environment("TEMP") != "" else "/tmp"
	_saida = FileAccess.open(pasta.path_join(ARQUIVO_SAIDA), FileAccess.WRITE)
	await _jornada_completa()
	await _purga_pelo_terminal()
	_log("[TESTE FASE 7] %d verificações, %d falhas" % [_total, _falhas])
	GameState.resetar_repositorio()
	get_tree().quit(1 if _falhas > 0 else 0)


func _frames() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _novo_terminal() -> TerminalCommandInterpreter:
	var terminal := TerminalCommandInterpreter.new()
	add_child(terminal)
	terminal.configurar_comandos(["help", "status", "log", "add", "commit", "revert", "stash", "reset", "reflog"])
	return terminal


func _jornada_completa() -> void:
	_log("== Jornada completa, com erros pelo caminho ==")
	GameState.resetar_repositorio()
	var fase := (load("res://fases/reset/reset.tscn") as PackedScene).instantiate()
	add_child(fase)
	await _frames()
	var terminal := _novo_terminal()
	var portal: ExitArea = fase.get_node("PortalSaida")

	# --- montagem: a Câmara começa direto
	_ok(EstadoRetorno.variante() == "reset", "a cena da Fase 7 usa a variante reset")
	_ok(EstadoRetorno.versionado("mapa_saida.map") and EstadoRetorno.versionado("camara.map"), "a história de base tem a câmara e o mapa da saída")
	_ok(EstadoRetorno.flag("z3a_setup") and GameState.historico()[0]["mensagem"] == "Planta apressada", "a Câmara monta o commit apressado da planta")
	_ok(EstadoRetorno.etapa() == "soft", "etapa: reset --soft")
	_ok("reset" in GameState.comandos_liberados and "revert" not in GameState.comandos_liberados, "reset liberado; revert não é desta fase")
	_ok("ainda não foi apresentado" in terminal.execute_command("git reflog"), "reflog bloqueado antes da Purga")
	_ok(fase.get_node_or_null("Ponte") == null and fase.get_node_or_null("Alavanca") == null, "a cena não tem a Ponte nem o Corredor")

	# --- Área 3: reset (erro primeiro: --hard destrói a planta)
	terminal.execute_command("git reset --hard HEAD~1")
	await _frames()
	_ok(not EstadoRetorno.existe("planta.map") and EstadoRetorno.etapa() == "restaurar", "reset --hard destrói a planta e a câmara fica sem saída")
	_ok(EstadoRetorno.restaurar_camara(), "o Altar de Retorno restaura a câmara")
	await _frames()
	_ok(EstadoRetorno.etapa() == "soft" and EstadoRetorno.versionado("planta.map"), "a câmara volta ao começo")

	terminal.execute_command("git reset --soft HEAD~1")
	await _frames()
	_ok(EstadoRetorno.flag("soft_ok") and EstadoRetorno.na_caixa("planta.map"), "reset --soft volta o commit e mantém a planta na caixa")
	_ok(EstadoRetorno.etapa() == "commit" and "commit" in GameState.comandos_liberados, "etapa: recommit (comando liberado)")
	terminal.execute_command("git commit -m \"planta\"")
	await _frames()
	_ok(EstadoRetorno.flag("commit_ok") and EstadoRetorno.versionado("planta.map"), "a planta é registrada direito")
	_ok(EstadoRetorno.flag("z3b_setup") and GameState.historico()[0]["mensagem"] == "Experimento arriscado", "aparece o commit do experimento")
	_ok(EstadoRetorno.etapa() == "hard", "etapa: reset --hard")

	# --- erro: --soft no lugar do --hard
	terminal.execute_command("git reset --soft HEAD~1")
	await _frames()
	_ok(EstadoRetorno.na_caixa("experimento.map") and EstadoRetorno.etapa() == "restaurar", "reset --soft não destrói o experimento: a câmara pede restauração")
	_ok(EstadoRetorno.restaurar_camara(), "o altar restaura de novo")
	await _frames()
	_ok(EstadoRetorno.etapa() == "hard", "de volta à etapa do --hard")
	_ok(portal.locked, "o portal ainda está bloqueado")

	terminal.execute_command("git reset --hard HEAD~1")
	await _frames()
	_ok(EstadoRetorno.flag("hard_ok") and not EstadoRetorno.existe("experimento.map"), "reset --hard destrói o experimento")
	_ok(EstadoRetorno.versionado("planta.map"), "a planta continua no histórico")
	_ok(portal.locked and not EstadoRetorno.flag("purga"), "o portal ainda não abre: falta a Purga")
	# --- a Purga: um reset --hard que não foi do jogador
	_ok(EstadoRetorno.executar_purga(), "a Purga acontece depois do --hard do jogador")
	fase.notificar()
	await _frames()
	_ok(not EstadoRetorno.versionado("mapa_saida.map") and not EstadoRetorno.versionado("planta.map"), "a Purga apaga o mapa da saída e a planta")
	_ok(EstadoRetorno.etapa() == "reflog" and "reflog" in GameState.comandos_liberados, "etapa: reflog (comando liberado)")
	_ok(portal.locked, "o portal continua bloqueado")
	var reflog := terminal.execute_command("git reflog")
	_ok("HEAD@{1}" in reflog and "reset" in reflog, "git reflog mostra os movimentos do HEAD, com o reset da Purga")
	await _frames()
	_ok(EstadoRetorno.etapa() == "recuperar", "etapa: recuperar")
	_ok("não é um commit válido" in terminal.execute_command("git reset --hard HEAD@{99}"), "HEAD@{n} fora do reflog é recusado")
	terminal.execute_command("git reset --hard HEAD@{1}")
	await _frames()
	_ok(EstadoRetorno.versionado("mapa_saida.map") and EstadoRetorno.versionado("planta.map"), "reset --hard HEAD@{1} traz o mapa e a planta de volta")
	_ok(not EstadoRetorno.existe("experimento.map"), "o experimento continua fora")
	_ok(EstadoRetorno.flag("reflog_ok") and EstadoRetorno.etapa() == "concluido" and not portal.locked, "o portal abre e a fase conclui")
	var fantasma: Dictionary = GameState.commits.back()
	_ok(fantasma.get("misterio", false) and GameState.obter_head() != fantasma["id"], "o gancho aberto: um commit fantasma ilegível que o jogador não criou")
	_ok(GameState.historico().filter(func(x): return x["id"] == fantasma["id"]).is_empty(), "o fantasma não faz parte do histórico (nenhuma branch o alcança)")

	fase.queue_free()
	terminal.queue_free()
	await _frames()


## A Purga dispara sozinha quando o jogador fecha o terminal depois do seu reset --hard.
func _purga_pelo_terminal() -> void:
	_log("== A Purga dispara ao fechar o terminal ==")
	GameState.resetar_repositorio()
	var fase := (load("res://fases/reset/reset.tscn") as PackedScene).instantiate()
	add_child(fase)
	await _frames()
	var terminal := _novo_terminal()
	GameState.terminal_aberto.emit()
	terminal.execute_command("git reset --soft HEAD~1")
	terminal.execute_command("git commit -m \"planta\"")
	await _frames()
	terminal.execute_command("git reset --hard HEAD~1")
	await _frames()
	_ok(EstadoRetorno.flag("hard_ok") and not EstadoRetorno.flag("purga"), "com o terminal aberto, a Purga espera")
	GameState.terminal_fechado.emit()
	await get_tree().create_timer(fase.ATRASO_PURGA + 0.5).timeout
	_ok(EstadoRetorno.flag("purga") and EstadoRetorno.etapa() == "reflog", "terminal fechado: a Purga acontece sozinha")
	fase.queue_free()
	terminal.queue_free()
	await _frames()
