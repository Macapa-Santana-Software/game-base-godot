class_name LiberadorComandosFase4 extends Node
## Decide QUAIS comandos Git o terminal oferece em cada momento da Fase 4, a partir de
## fatos reais do repositório (flags derivadas do ProgressoFase4). Não guarda estado
## próprio: recalcula a cada mudança. O terminal só recebe a lista.
##
## A Fase 4 é a ELEVADA da trilha (docs/TRILHA_PEDAGOGICA.md §6): nenhum comando novo, e os já
## aprendidos ficam liberados desde o início (escolher o comando é a habilidade cobrada). A única trava
## que fica é a do merge: antes de as duas linhas divergirem, ele faria um fast-forward e a fase ficaria
## sem saída (o eco da vida já estaria versionado e não haveria como divergir de novo).
## `liberar_tudo` (Inspetor) volta à liberação gradual antiga, abaixo, se for preciso.
##
## Ordem pedagógica (só com liberar_tudo desligado):
##   status, log            sempre
##   branch                 depois de consultar o histórico (git log)
##   switch                 depois que vida-alternativa existe
##   add, commit            com vida-alternativa existindo, enquanto se está nela ou
##                          depois que ela já recebeu seu commit (para registrar o de main)
##   merge                  em main, depois que as duas linhas receberam commits próprios

@onready var progresso: ProgressoFase4 = $"../Progresso"

## Elevada: todos os comandos da fase liberados desde o início.
@export var liberar_tudo: bool = true

const TODOS: Array[String] = ["status", "log", "branch", "switch", "add", "commit"]


func _ready() -> void:
	progresso.flag_alterada.connect(func(_nome: StringName, _valor: bool) -> void: _atualizar())
	progresso.branch_ativa_mudou.connect(func(_anterior: StringName, _nova: StringName) -> void: _atualizar())
	_atualizar()


func comandos_liberados() -> Array[String]:
	if liberar_tudo:
		var todos: Array[String] = TODOS.duplicate()
		if _pode_mesclar():
			todos.append("merge")
		return todos
	var lista: Array[String] = ["status", "log"]
	if progresso.obter(ProgressoFase4.LOG_CONSULTADO):
		lista.append("branch")
	if progresso.obter(ProgressoFase4.BRANCH_CRIADA):
		lista.append("switch")
		if progresso.obter(ProgressoFase4.NA_VIDA_ALTERNATIVA) or progresso.obter(ProgressoFase4.COMMIT_VIDA):
			lista.append("add")
			lista.append("commit")
	if _pode_mesclar():
		lista.append("merge")
	return lista


## Em main, com as duas linhas já divergidas: o merge cria o commit com dois pais.
func _pode_mesclar() -> bool:
	return progresso.branch_ativa() == ProgressoFase4.BRANCH_MAIN \
		and progresso.obter(ProgressoFase4.COMMIT_VIDA) and progresso.obter(ProgressoFase4.COMMIT_MAIN)


func _atualizar() -> void:
	progresso.publicar_comandos(comandos_liberados())
