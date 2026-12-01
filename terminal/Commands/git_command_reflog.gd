class_name GitCommand_Reflog extends GitCommand
## `git reflog`: o diário dos movimentos do HEAD, do mais recente (HEAD@{0}) ao mais antigo.
## Mostra até os commits que um `reset --hard` deixou para trás: é a rede de segurança do Git.
## A lógica (e o aviso `reflog_consultado`) está no GameState.

func execute(args: Array[String], _raw_input: String) -> String:
	if not args.is_empty():
		return GameState.registrar_falha("reflog", GameState.FALHA_USO_INCORRETO,
			"[color=#FF6B6B]Erro: Uso correto: git reflog[/color]")
	return GameState.formatar_reflog()["mensagem"]
