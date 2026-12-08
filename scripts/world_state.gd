extends RefCounted
## Estado narrativo persistente. Independente da vida/morte do herói.

const SAVE_PATH: String = "user://labirinto_mundo.cfg"
const CHOICES: Dictionary = {
	"portao": ["socorrer", "recolher"],
	"lyra": ["ajudar", "abandonar"],
	"necromante": ["libertar", "igreja", "ignorar"],
	"aldeia": ["avisar", "silenciar"],
	"selo": ["restaurar", "romper"],
}

var _save_blocked: bool = false
var day: int = 1
var corruption: int = 2
var checkpoint_room: int = 1
var chapter_completed: bool = false
var hero_level: int = 1
var hero_xp: int = 0
var hero_xp_needed: int = 26
var decisions: Dictionary = {}
var flags: Dictionary = {}
var reputation: Dictionary = {"vila": 0, "guilda": 0, "igreja": 0}
var history: Array = []

func has_decision(event_id: String) -> bool:
	return decisions.has(event_id)

func get_decision(event_id: String) -> String:
	return String(decisions.get(event_id, ""))

func add_history(message: String) -> void:
	while history.size() >= 60:
		history.pop_front()
	history.append("Dia %d — %s" % [day, message])

func record_decision(event_id: String, choice_id: String) -> bool:
	if has_decision(event_id) or not CHOICES.has(event_id):
		return false
	if not CHOICES[event_id].has(choice_id):
		return false
	decisions[event_id] = choice_id
	match event_id:
		"portao":
			if choice_id == "socorrer":
				reputation["vila"] += 2
				flags["vigia_salvo"] = true
				add_history("Você salvou o vigia do portão. A vila ouviu a história.")
			else:
				corruption += 1
				flags["reliquia_levada"] = true
				add_history("Você retirou a relíquia enquanto o vigia pedia socorro.")
		"lyra":
			if choice_id == "ajudar":
				reputation["guilda"] += 2
				flags["lyra_aliada"] = true
				add_history("Lyra foi resgatada e prometeu retribuir a ajuda.")
			else:
				reputation["guilda"] -= 1
				flags["lyra_abandonada"] = true
				add_history("Lyra ficou para trás, cercada pelos monstros.")
		"necromante":
			if choice_id == "libertar":
				corruption += 3
				reputation["igreja"] -= 2
				flags["necromante_livre"] = true
				add_history("Você libertou o necromante. A energia do labirinto mudou.")
			elif choice_id == "igreja":
				corruption = maxi(0, corruption - 1)
				reputation["igreja"] += 2
				flags["necromante_capturado"] = true
				add_history("Você entregou o necromante à Ordem da Aurora.")
			else:
				flags["necromante_ignorado"] = true
				add_history("Você deixou o prisioneiro na cela e seguiu adiante.")
		"aldeia":
			if choice_id == "avisar":
				reputation["vila"] += 3
				flags["vila_alertada"] = true
				add_history("Mensageiros avisaram a vila sobre os monstros.")
			else:
				reputation["vila"] -= 2
				flags["vila_sem_aviso"] = true
				add_history("Você ocultou a ameaça e vendeu informações a um mercador.")
		"selo":
			if choice_id == "restaurar":
				corruption = maxi(0, corruption - 2)
				flags["selo_restaurado"] = true
				add_history("Você restaurou parte do selo antes de enfrentar o Curador.")
			else:
				corruption += 3
				flags["selo_rompido"] = true
				add_history("Você rompeu o selo para obter força. A corrupção aumentou.")
	save()
	return true

func advance_day() -> void:
	day += 1
	if get_decision("necromante") == "ignorar" and day >= 3 and not flags.has("necromante_escapou"):
		flags["necromante_escapou"] = true
		corruption += 2
		add_history("O prisioneiro escapou. Rituais surgiram nos andares inferiores.")
	if get_decision("lyra") == "abandonar" and day >= 3 and not flags.has("lyra_rival"):
		flags["lyra_rival"] = true
		add_history("Lyra sobreviveu e se juntou aos aventureiros rivais.")
	if get_decision("aldeia") == "silenciar" and day >= 4 and not flags.has("vila_atacada"):
		flags["vila_atacada"] = true
		reputation["vila"] -= 2
		add_history("A vila sofreu um ataque antes de receber qualquer aviso.")
	save()

func activate_checkpoint(room_number: int) -> void:
	if room_number > checkpoint_room and room_number <= 5:
		checkpoint_room = room_number
		add_history("Marco de exploração ativado no andar %d." % checkpoint_room)
		save()

func mark_chapter_complete() -> void:
	if not chapter_completed:
		chapter_completed = true
		add_history("O Curador foi derrotado, mas o destino da região permanece aberto.")
		save()

func get_world_summary() -> String:
	var disposition := "calmo" if corruption <= 2 else ("instável" if corruption <= 6 else "corrompido")
	return "Dia %d  |  Labirinto: %s (%d)\nReputação — vila: %+d  guilda: %+d  ordem: %+d" % [
		day, disposition, corruption,
		int(reputation.get("vila", 0)), int(reputation.get("guilda", 0)), int(reputation.get("igreja", 0))
	]

func get_epilogue() -> String:
	var result := "O Curador caiu. "
	if flags.has("selo_restaurado"):
		result += "O selo conteve a energia sob a montanha. "
	else:
		result += "A energia liberada abriu fendas em outros andares. "
	if flags.has("vila_atacada"):
		result += "A vila já havia sido atacada em sua ausência. "
	elif flags.has("vila_alertada"):
		result += "Os moradores tiveram tempo para preparar suas defesas. "
	else:
		result += "A vila ainda desconhece parte do perigo. "
	if flags.has("lyra_aliada"):
		result += "Lyra promete investigar a origem das fendas."
	elif flags.has("lyra_rival"):
		result += "Lyra agora lidera um grupo rival."
	else:
		result += "Não se sabe qual será o próximo passo de Lyra."
	return result

func save() -> void:
	if _save_blocked:
		push_warning("Gravação bloqueada para preservar o arquivo de mundo existente.")
		return
	var file := ConfigFile.new()
	file.set_value("mundo", "versao", 1)
	file.set_value("mundo", "dia", day)
	file.set_value("mundo", "corrupcao", corruption)
	file.set_value("mundo", "marco", checkpoint_room)
	file.set_value("mundo", "capitulo_concluido", chapter_completed)
	file.set_value("heroi", "nivel", hero_level)
	file.set_value("heroi", "experiencia", hero_xp)
	file.set_value("heroi", "proxima_meta", hero_xp_needed)
	file.set_value("mundo", "decisoes", decisions)
	file.set_value("mundo", "marcadores", flags)
	file.set_value("mundo", "reputacao", reputation)
	file.set_value("mundo", "historico", history)
	var err := file.save(SAVE_PATH)
	if err != OK:
		push_warning("Falha ao salvar o mundo (código %d)." % err)

func load() -> void:
	var file := ConfigFile.new()
	var err := file.load(SAVE_PATH)
	if err != OK:
		_save_blocked = err != ERR_FILE_NOT_FOUND
		if _save_blocked:
			push_warning("Falha ao ler o mundo; arquivo existente preservado.")
		return
	if file.get_value("mundo", "versao", 1) != 1:
		_save_blocked = true
		push_warning("Versão do estado narrativo incompatível; arquivo preservado.")
		return
	_save_blocked = false
	day = maxi(1, int(file.get_value("mundo", "dia", 1)))
	corruption = maxi(0, int(file.get_value("mundo", "corrupcao", 2)))
	checkpoint_room = clampi(int(file.get_value("mundo", "marco", 1)), 1, 5)
	chapter_completed = bool(file.get_value("mundo", "capitulo_concluido", false))
	hero_level = maxi(1, int(file.get_value("heroi", "nivel", 1)))
	hero_xp = maxi(0, int(file.get_value("heroi", "experiencia", 0)))
	hero_xp_needed = maxi(26, int(file.get_value("heroi", "proxima_meta", 26)))
	var recorded_decisions: Variant = file.get_value("mundo", "decisoes", {})
	if recorded_decisions is Dictionary:
		decisions = recorded_decisions.duplicate(true)
	var recorded_flags: Variant = file.get_value("mundo", "marcadores", {})
	if recorded_flags is Dictionary:
		flags = recorded_flags.duplicate(true)
	var recorded_reputation: Variant = file.get_value("mundo", "reputacao", {})
	if recorded_reputation is Dictionary:
		for key in ["vila", "guilda", "igreja"]:
			reputation[key] = int(recorded_reputation.get(key, 0))
	var recorded_history: Variant = file.get_value("mundo", "historico", [])
	if recorded_history is Array:
		history = recorded_history.duplicate(true)
		while history.size() > 60:
			history.pop_front()
