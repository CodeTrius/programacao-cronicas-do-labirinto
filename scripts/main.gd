extends Node2D
## Crônicas do Labirinto — protótipo original para Android.
## Desenhado em formas vetoriais: não exige imagens ou plugins externos.

const SCREEN_W: float = 540.0
const SCREEN_H: float = 960.0
const MAP_X: float = 27.0
const MAP_Y: float = 138.0
const CELL: float = 54.0
const COLS: int = 9
const ROWS: int = 12
const FINAL_ROOM: int = 5
const STORY_BY_ROOM: Dictionary = {
	1: "portao", 2: "lyra", 3: "necromante", 4: "aldeia", 5: "selo"
}
const WorldStateScript = preload("res://scripts/world_state.gd")
const SAVE_PATH: String = "user://labirinto.cfg"

const BG: Color = Color("#0b1022")
const LIGHT: Color = Color("#edf1ff")
const GOLD: Color = Color("#f3cc7b")
const MANA_COLOR: Color = Color("#68cbed")
const HP_COLOR: Color = Color("#f07991")
const ACCENT: Color = Color("#a48aff")

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var world = WorldStateScript.new()

var phase: String = "menu"
var elapsed: float = 0.0
var room: int = 1
var level: int = 1
var hp: float = 100.0
var max_hp: float = 100.0
var mana: float = 100.0
var max_mana: float = 100.0
var attack_damage: int = 14
var attack_period: float = 0.53
var attack_timer: float = 0.0
var move_speed: float = 167.0
var armor: int = 0
var rune_damage: int = 25
var xp: int = 0
var xp_needed: int = 26
var kills: int = 0
var run_fragments: int = 0
var permanent_fragments: int = 0
var meta_power: int = 0
var meta_vigor: int = 0
var best_room: int = 0
var wins: int = 0

var hero_pos: Vector2 = Vector2(270.0, 651.0)
var facing: Vector2 = Vector2.DOWN
var hit_flash: float = 0.0
var invulnerable: float = 0.0
var pulse_cooldown: float = 0.0
var rune_targeting: bool = false
var joystick_touch: int = -1
var mouse_joystick: bool = false
var joystick_dir: Vector2 = Vector2.ZERO
var hazard_phase: float = 0.0
var hazard_damage_timer: float = 0.0

var walls: Array[Vector2i] = []
var hazards: Array[Vector2i] = []
var traps: Array[Dictionary] = []
var enemies: Array[Dictionary] = []
var shots: Array[Dictionary] = []
var enemy_shots: Array[Dictionary] = []
var texts: Array[Dictionary] = []
var spawn_remaining: int = 0
var spawn_timer: float = 0.0
var room_finished: bool = false
var finish_timer: float = 0.0
var room_banner: String = ""
var banner_time: float = 0.0

var ui_layer: CanvasLayer
var ui_root: Control
var overlay: Control
var status_label: Label
var instruction_label: Label
var rune_button: Button
var pulse_button: Button

func _ready() -> void:
	rng.randomize()
	randomize()
	load_game()
	world.load()
	build_interface()
	show_menu()

func build_interface() -> void:
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)
	ui_root = Control.new()
	ui_root.size = Vector2(SCREEN_W, SCREEN_H)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(ui_root)

	status_label = make_label(ui_root, Vector2(24, 13), Vector2(492, 56), "", 20, LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	instruction_label = make_label(ui_root, Vector2(34, 781), Vector2(472, 37), "", 15, Color("#bac6e9"), HORIZONTAL_ALIGNMENT_CENTER)
	rune_button = make_button(ui_root, Vector2(328, 823), Vector2(183, 61), "RUNA (30)", Callable(self, "toggle_rune"), true)
	pulse_button = make_button(ui_root, Vector2(328, 893), Vector2(183, 54), "PULSO (55)", Callable(self, "cast_pulse"), true)
	update_hud()

func make_label(parent: Control, pos: Vector2, dimensions: Vector2, caption: String, font_size: int = 20, color: Color = LIGHT, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.position = pos
	label.size = dimensions
	label.text = caption
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func make_button(parent: Control, pos: Vector2, dimensions: Vector2, caption: String, handler: Callable, compact: bool = false) -> Button:
	var button := Button.new()
	button.position = pos
	button.size = dimensions
	button.text = caption
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_color_override("font_color", LIGHT)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_font_size_override("font_size", 19 if compact else 22)
	for state_name in ["normal", "hover", "pressed", "disabled"]:
		var background := StyleBoxFlat.new()
		background.bg_color = Color("#332e57") if compact else Color("#514183")
		if state_name == "hover":
			background.bg_color = Color("#6953a2")
		elif state_name == "pressed":
			background.bg_color = Color("#8570c7")
		elif state_name == "disabled":
			background.bg_color = Color("#26283c")
		background.border_color = Color("#a58fe0")
		background.set_border_width_all(2)
		background.set_corner_radius_all(13)
		button.add_theme_stylebox_override(state_name, background)
	button.pressed.connect(handler)
	parent.add_child(button)
	return button

func create_overlay() -> Control:
	clear_overlay()
	overlay = Control.new()
	overlay.position = Vector2.ZERO
	overlay.size = Vector2(SCREEN_W, SCREEN_H)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_root.add_child(overlay)
	var shadow := ColorRect.new()
	shadow.color = Color(0.015, 0.018, 0.045, 0.88)
	shadow.size = Vector2(SCREEN_W, SCREEN_H)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(shadow)
	return overlay

func clear_overlay() -> void:
	if overlay != null and is_instance_valid(overlay):
		overlay.queue_free()
		overlay = null

func panel(parent: Control, rect: Rect2) -> void:
	var box := Panel.new()
	box.position = rect.position
	box.size = rect.size
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#1b203d")
	style.border_color = Color("#7b6ca7")
	style.set_border_width_all(2)
	style.set_corner_radius_all(22)
	style.shadow_color = Color(0, 0, 0, 0.32)
	style.shadow_size = 13
	box.add_theme_stylebox_override("panel", style)
	parent.add_child(box)

func get_story_event(event_id: String) -> Dictionary:
	match event_id:
		"portao":
			return {
				"title": "O VIGIA E A RELÍQUIA",
				"body": "Na entrada das ruínas, uma coluna desaba sobre um vigia. Uma relíquia brilhante ficou exposta entre os escombros. Monstros se aproximam. Não há tempo para fazer tudo.",
				"choices": [
					{"id": "socorrer", "text": "Erguer as pedras e salvar o vigia"},
					{"id": "recolher", "text": "Pegar a relíquia e seguir"},
				]
			}
		"lyra":
			var intro := "Lyra, uma exploradora, está presa em uma armadilha. Criaturas avançam por um corredor lateral."
			if world.flags.has("vigia_salvo"):
				intro += " Ela reconhece o símbolo do vigia que você salvou."
			elif world.flags.has("reliquia_levada"):
				intro += " Seu olhar se detém na relíquia que você carrega."
			return {
				"title": "A AVENTUREIRA LYRA",
				"body": intro + " Soltá-la exige abandonar temporariamente a passagem mais segura.",
				"choices": [
					{"id": "ajudar", "text": "Libertar Lyra e lutar ao lado dela"},
					{"id": "abandonar", "text": "Seguir sem se envolver"},
				]
			}
		"necromante":
			var warning := "Um homem algemado afirma conhecer a origem das ruínas. A Ordem da Aurora deseja sua captura."
			if world.flags.has("lyra_aliada"):
				warning += " Lyra pede cautela: as correntes parecem conter magia antiga."
			return {
				"title": "O HOMEM NA CELA",
				"body": warning + " Ele oferece ensinamentos proibidos em troca de liberdade.",
				"choices": [
					{"id": "libertar", "text": "Libertá-lo e aceitar a oferta"},
					{"id": "igreja", "text": "Entregá-lo à Ordem da Aurora"},
					{"id": "ignorar", "text": "Deixá-lo preso e continuar"},
				]
			}
		"aldeia":
			var threat := "Mensagens interceptadas indicam que criaturas sairão do labirinto em direção à vila."
			if world.flags.has("necromante_livre"):
				threat += " Desde a libertação do prisioneiro, os sinais de magia aumentaram."
			elif world.flags.has("necromante_capturado"):
				threat += " A Ordem afirma que pode ajudar a defender as casas."
			return {
				"title": "A VILA AMEAÇADA",
				"body": threat + " Um mercador oferece pagamento para manter a descoberta em segredo até evacuar seus bens.",
				"choices": [
					{"id": "avisar", "text": "Enviar um alerta aos moradores"},
					{"id": "silenciar", "text": "Aceitar o pagamento pelo silêncio"},
				]
			}
		"selo":
			return {
				"title": "O SELO DO CURADOR",
				"body": "Antes da sala final, você encontra o selo que mantém o Curador preso. Pode reforçá-lo e enfrentar um guardião enfraquecido ou romper suas inscrições para absorver energia instável. O labirinto responderá ao resultado.",
				"choices": [
					{"id": "restaurar", "text": "Restaurar as inscrições do selo"},
					{"id": "romper", "text": "Romper o selo e absorver a energia"},
				]
			}
	return {"title": "EVENTO DESCONHECIDO", "body": "", "choices": []}

func show_story_event(event_id: String) -> void:
	phase = "story"
	joystick_dir = Vector2.ZERO
	var event_data: Dictionary = get_story_event(event_id)
	var root := create_overlay()
	panel(root, Rect2(32, 135, 476, 705))
	make_label(root, Vector2(65, 160), Vector2(410, 78), String(event_data["title"]), 27, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	make_label(root, Vector2(70, 252), Vector2(400, 244), String(event_data["body"]), 19, LIGHT)
	var choices: Array = event_data["choices"]
	for i in range(choices.size()):
		var option: Dictionary = choices[i]
		make_button(root, Vector2(71, 524 + i * 82), Vector2(398, 69), String(option["text"]), Callable(self, "choose_story").bind(event_id, String(option["id"])), true)
	make_label(root, Vector2(69, 778), Vector2(402, 45), "As decisões são registradas automaticamente.", 15, MANA_COLOR, HORIZONTAL_ALIGNMENT_CENTER)
	update_hud()

func choose_story(event_id: String, choice_id: String) -> void:
	if phase != "story" or not world.record_decision(event_id, choice_id):
		return
	apply_choice_bonus(event_id, choice_id)
	if event_id == "selo":
		for i in range(enemies.size()):
			if enemies[i]["type"] == "boss":
				var boss: Dictionary = enemies[i]
				var boss_hp := maxi(145, 210 + world.corruption * 7 - (25 if world.flags.has("lyra_aliada") else 0) - (20 if world.flags.has("selo_restaurado") else 0))
				boss["hp"] = float(boss_hp)
				boss["max_hp"] = float(boss_hp)
				enemies[i] = boss
	phase = "story_result"
	var root := create_overlay()
	panel(root, Rect2(35, 226, 470, 511))
	make_label(root, Vector2(65, 258), Vector2(410, 77), "A ESCOLHA FOI FEITA", 27, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	make_label(root, Vector2(72, 354), Vector2(396, 166), get_consequence_text(event_id, choice_id), 20, LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	make_label(root, Vector2(66, 528), Vector2(410, 72), world.get_world_summary(), 15, MANA_COLOR, HORIZONTAL_ALIGNMENT_CENTER)
	make_button(root, Vector2(94, 631), Vector2(352, 66), "CONTINUAR EXPLORAÇÃO", Callable(self, "resume_story"))

func resume_story() -> void:
	clear_overlay()
	phase = "playing"
	room_banner = "SUAS AÇÕES TÊM CONSEQUÊNCIAS"
	banner_time = 2.4
	update_hud()

func get_consequence_text(event_id: String, choice_id: String) -> String:
	match event_id + ":" + choice_id:
		"portao:socorrer": return "O vigia sobrevive. A notícia chega à vila. Você recebe proteção adicional."
		"portao:recolher": return "A relíquia amplifica suas runas, mas também a corrupção das ruínas."
		"lyra:ajudar": return "Lyra se torna sua aliada. Seus ataques recebem um reforço."
		"lyra:abandonar": return "Você segue adiante. Lyra pode lembrar que foi deixada para trás."
		"necromante:libertar": return "O prisioneiro oferece poder arcano. A Ordem se volta contra você."
		"necromante:igreja": return "A Ordem lhe concede uma proteção. O prisioneiro é levado embora."
		"necromante:ignorar": return "As correntes continuam fechadas. Por enquanto."
		"aldeia:avisar": return "A vila prepara suas defesas. Você recupera parte das forças."
		"aldeia:silenciar": return "Você recebe fragmentos, mas deixa a vila sem aviso."
		"selo:restaurar": return "As inscrições protegem a região e enfraquecem o Curador."
		"selo:romper": return "Você recebe força, mas a energia liberada corrompe o labirinto."
	return "A decisão foi registrada no diário."

func apply_choice_bonus(event_id: String, choice_id: String) -> void:
	match event_id + ":" + choice_id:
		"portao:socorrer":
			max_hp += 20.0
			hp += 20.0
		"portao:recolher": rune_damage += 10
		"lyra:ajudar": attack_damage += 4
		"necromante:libertar":
			max_mana += 25.0
			mana += 25.0
		"necromante:igreja": armor += 2
		"aldeia:avisar": hp = minf(max_hp, hp + 35.0)
		"aldeia:silenciar": run_fragments += 12
		"selo:restaurar": armor += 2
		"selo:romper": attack_damage += 6

func apply_persistent_story_bonuses() -> void:
	if world.get_decision("portao") == "socorrer":
		max_hp += 20.0
		hp += 20.0
	elif world.get_decision("portao") == "recolher":
		rune_damage += 10
	if world.get_decision("lyra") == "ajudar":
		attack_damage += 4
	if world.get_decision("necromante") == "libertar":
		max_mana += 25.0
		mana += 25.0
	elif world.get_decision("necromante") == "igreja":
		armor += 2
	if world.get_decision("selo") == "restaurar":
		armor += 2
	elif world.get_decision("selo") == "romper":
		attack_damage += 6

func show_menu() -> void:
	phase = "menu"
	rune_targeting = false
	var root := create_overlay()
	panel(root, Rect2(39, 90, 462, 794))
	make_label(root, Vector2(68, 119), Vector2(406, 91), "CRÔNICAS DO\nLABIRINTO", 35, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	make_label(root, Vector2(63, 218), Vector2(414, 88), "CAPÍTULO I — O SELO DAS RUÍNAS\nSuas escolhas mudam NPCs, facções e o mundo.", 18, LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	make_label(root, Vector2(64, 309), Vector2(412, 64), world.get_world_summary(), 15, MANA_COLOR, HORIZONTAL_ALIGNMENT_CENTER)
	make_button(root, Vector2(86, 385), Vector2(368, 63), "EXPLORAR DESDE O PORTÃO", Callable(self, "start_run"))
	if world.checkpoint_room > 1:
		make_button(root, Vector2(86, 457), Vector2(368, 59), "CONTINUAR DO ANDAR %d" % world.checkpoint_room, Callable(self, "start_run").bind(true), true)
	else:
		make_label(root, Vector2(98, 463), Vector2(344, 42), "O primeiro marco fica após o andar 2.", 16, Color("#c3c7dc"), HORIZONTAL_ALIGNMENT_CENTER)
	var cost_power := 12 + meta_power * 10
	var cost_vigor := 12 + meta_vigor * 10
	make_button(root, Vector2(86, 532), Vector2(368, 57), "ATQ +3  |  %d fragmentos" % cost_power, Callable(self, "purchase_power"), true)
	make_button(root, Vector2(86, 597), Vector2(368, 57), "VIDA +15  |  %d fragmentos" % cost_vigor, Callable(self, "purchase_vigor"), true)
	make_button(root, Vector2(86, 675), Vector2(368, 60), "DIÁRIO DO MUNDO", Callable(self, "show_journal"), true)
	make_label(root, Vector2(72, 758), Vector2(396, 100), "Herói nível %d  |  Fragmentos: %d\nMelhor sala: %d  |  Capítulo concluído: %s" % [world.hero_level, permanent_fragments, best_room, "SIM" if world.chapter_completed else "NÃO"], 16, Color("#c2c6dd"), HORIZONTAL_ALIGNMENT_CENTER)
	update_hud()
	queue_redraw()

func show_journal() -> void:
	phase = "journal"
	var root := create_overlay()
	panel(root, Rect2(26, 77, 488, 807))
	make_label(root, Vector2(55, 108), Vector2(430, 56), "DIÁRIO DO MUNDO", 31, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	make_label(root, Vector2(55, 181), Vector2(430, 78), world.get_world_summary(), 17, MANA_COLOR, HORIZONTAL_ALIGNMENT_CENTER)
	make_label(root, Vector2(55, 271), Vector2(430, 37), "ACONTECIMENTOS REGISTRADOS", 19, LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	var lines := "Nenhum acontecimento registrado. Entre no labirinto." if world.history.is_empty() else ""
	var first := maxi(0, world.history.size() - 6)
	for i in range(first, world.history.size()):
		lines += "• " + String(world.history[i]) + "\n\n"
	make_label(root, Vector2(65, 317), Vector2(410, 438), lines, 16, Color("#d4d9ef"))
	make_button(root, Vector2(97, 782), Vector2(346, 61), "VOLTAR AO MENU", Callable(self, "show_menu"))

func purchase_power() -> void:
	var cost := 12 + meta_power * 10
	if permanent_fragments >= cost:
		permanent_fragments -= cost
		meta_power += 1
		save_game()
	show_menu()

func purchase_vigor() -> void:
	var cost := 12 + meta_vigor * 10
	if permanent_fragments >= cost:
		permanent_fragments -= cost
		meta_vigor += 1
		save_game()
	show_menu()

func start_run(from_checkpoint: bool = false) -> void:
	phase = "playing"
	if world.flags.has("expedicao_iniciada"):
		world.advance_day()
	else:
		world.flags["expedicao_iniciada"] = true
		world.add_history("Você entrou no labirinto pela primeira vez.")
		world.save()
	room = world.checkpoint_room if from_checkpoint else 1
	level = world.hero_level

	max_hp = 100.0 + meta_vigor * 15.0 + float(level - 1) * 5.0
	hp = max_hp
	max_mana = 100.0
	mana = max_mana
	attack_damage = 14 + meta_power * 3 + (level - 1) + (room - 1) * 3
	attack_period = 0.53
	attack_timer = 0.2
	move_speed = 167.0
	armor = 0
	rune_damage = 25
	xp = world.hero_xp
	xp_needed = world.hero_xp_needed
	kills = 0
	run_fragments = 0
	pulse_cooldown = 0.0
	invulnerable = 0.0
	rune_targeting = false
	if room > 1:
		max_hp += float(room - 1) * 8.0
		hp = max_hp
	apply_persistent_story_bonuses()
	joystick_touch = -1
	joystick_dir = Vector2.ZERO
	mouse_joystick = false
	clear_overlay()
	start_room()

func start_room() -> void:
	hero_pos = Vector2(270, 651)
	enemies.clear()
	shots.clear()
	enemy_shots.clear()
	traps.clear()
	texts.clear()
	walls.clear()
	hazards.clear()
	hazard_phase = 0.0
	hazard_damage_timer = 0.0
	room_finished = false
	finish_timer = 0.0
	spawn_remaining = 4 + room * 2
	spawn_timer = 0.6
	for _i in range(4 + room):
		var candidate := Vector2i(rng.randi_range(2, 6), rng.randi_range(3, 7))
		if not walls.has(candidate):
			walls.append(candidate)
	for _j in range(3 + (1 if room >= 3 else 0)):
		var hazard := Vector2i(rng.randi_range(1, 7), rng.randi_range(2, 8))
		if not walls.has(hazard) and not hazards.has(hazard):
			hazards.append(hazard)
	if room == FINAL_ROOM:
		spawn_enemy(true)
		spawn_remaining = 7
	room_banner = "SALA %d — %s" % [room, "O CURADOR" if room == FINAL_ROOM else "NOVO DESAFIO"]
	banner_time = 2.8
	update_hud()
	queue_redraw()
	var encounter_id: String = String(STORY_BY_ROOM.get(room, ""))
	if encounter_id != "" and not world.has_decision(encounter_id):
		show_story_event(encounter_id)

func cell_center(cell: Vector2i) -> Vector2:
	return Vector2(MAP_X + (float(cell.x) + 0.5) * CELL, MAP_Y + (float(cell.y) + 0.5) * CELL)

func position_cell(point: Vector2) -> Vector2i:
	return Vector2i(floori((point.x - MAP_X) / CELL), floori((point.y - MAP_Y) / CELL))

func walkable_cell(tile: Vector2i) -> bool:
	return tile.x >= 1 and tile.x < COLS - 1 and tile.y >= 1 and tile.y < ROWS - 1 and not walls.has(tile)

func can_move_to(point: Vector2, radius: float) -> bool:
	for x_off in [-radius, radius]:
		for y_off in [-radius, radius]:
			if not walkable_cell(position_cell(point + Vector2(x_off, y_off))):
				return false
	return true

func spawn_enemy(boss: bool = false) -> void:
	var possible := Vector2i(4, 2)
	for _tries in range(45):
		var trial := Vector2i(rng.randi_range(1, 7), rng.randi_range(1, 8))
		if walkable_cell(trial) and cell_center(trial).distance_to(hero_pos) > 175.0:
			possible = trial
			break
	var kind := "slime"
	if boss:
		kind = "boss"
	elif room >= 3 and rng.randf() < (0.40 if world.corruption > 6 else 0.30):
		kind = "shade"
	elif room >= 2 and rng.randf() < 0.35:
		kind = "golem"
	var base_hp := 24 + room * 7
	var speed := 63.0 + room * 4.0
	var touch_damage := 8 + room * 2
	if kind == "golem":
		base_hp += 22
		speed *= 0.68
		touch_damage += 4
	elif kind == "shade":
		base_hp -= 5
		speed *= 1.14
	elif kind == "boss":
		base_hp = 210 + world.corruption * 7
		if world.flags.has("lyra_aliada"):
			base_hp -= 25
		if world.flags.has("selo_restaurado"):
			base_hp -= 20
		base_hp = maxi(145, base_hp)
		speed = 63.0
		touch_damage = 19
	enemies.append({
		"pos": cell_center(possible), "type": kind, "hp": float(base_hp), "max_hp": float(base_hp),
		"speed": speed, "damage": touch_damage, "touch_cd": 0.0, "slow": 0.0,
		"shoot_cd": 2.1 if kind == "boss" else 1.6 + rng.randf(),
	})

func _process(delta: float) -> void:
	elapsed += delta
	if phase != "playing":
		queue_redraw()
		return
	update_hero(delta)
	update_enemies(delta)
	update_shots(delta)
	update_traps(delta)
	update_hazards(delta)
	update_texts(delta)
	update_spawns(delta)
	mana = min(max_mana, mana + delta * 3.0)
	attack_timer -= delta
	if attack_timer <= 0.0:
		attack_timer = attack_period
		auto_attack()
	invulnerable = maxf(0.0, invulnerable - delta)
	hit_flash = maxf(0.0, hit_flash - delta)
	pulse_cooldown = maxf(0.0, pulse_cooldown - delta)
	banner_time = maxf(0.0, banner_time - delta)
	update_hud()
	queue_redraw()

func update_hero(delta: float) -> void:
	var direction := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		direction.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		direction.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		direction.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		direction.y += 1.0
	if joystick_dir.length_squared() > 0.01:
		direction = joystick_dir
	if direction.length_squared() > 1.0:
		direction = direction.normalized()
	if direction.length_squared() < 0.01:
		return
	facing = direction.normalized()
	var travel := direction * move_speed * delta
	if can_move_to(hero_pos + Vector2(travel.x, 0.0), 15.0):
		hero_pos.x += travel.x
	if can_move_to(hero_pos + Vector2(0.0, travel.y), 15.0):
		hero_pos.y += travel.y

func update_enemies(delta: float) -> void:
	for i in range(enemies.size() - 1, -1, -1):
		var foe: Dictionary = enemies[i]
		var pos: Vector2 = foe["pos"]
		var direction := (hero_pos - pos).normalized()
		foe["touch_cd"] = maxf(0.0, float(foe["touch_cd"]) - delta)
		foe["slow"] = maxf(0.0, float(foe["slow"]) - delta)
		var multiplier := 0.40 if float(foe["slow"]) > 0.0 else 1.0
		var speed: float = float(foe["speed"]) * multiplier
		var radius := 20.0 if foe["type"] == "boss" else 13.0
		var delta_pos := direction * speed * delta
		if can_move_to(pos + Vector2(delta_pos.x, 0.0), radius):
			pos.x += delta_pos.x
		if can_move_to(pos + Vector2(0.0, delta_pos.y), radius):
			pos.y += delta_pos.y
		foe["pos"] = pos
		var distance := pos.distance_to(hero_pos)
		if distance < radius + 15.0 and float(foe["touch_cd"]) <= 0.0:
			damage_hero(int(foe["damage"]))
			foe["touch_cd"] = 1.2
		if foe["type"] == "shade" or foe["type"] == "boss":
			foe["shoot_cd"] = float(foe["shoot_cd"]) - delta
			if float(foe["shoot_cd"]) <= 0.0 and distance < 360.0:
				fire_enemy_magic(pos, foe["type"] == "boss")
				foe["shoot_cd"] = 2.6 if foe["type"] == "boss" else 3.0
		enemies[i] = foe

func fire_enemy_magic(origin: Vector2, triple: bool) -> void:
	var direction := (hero_pos - origin).normalized()
	if triple:
		for offset in [-0.22, 0.0, 0.22]:
			enemy_shots.append({"pos": origin, "vel": direction.rotated(offset) * 177.0, "ttl": 3.0, "damage": 11})
	else:
		enemy_shots.append({"pos": origin, "vel": direction * 186.0, "ttl": 2.8, "damage": 9})

func update_shots(delta: float) -> void:
	for i in range(shots.size() - 1, -1, -1):
		var shot: Dictionary = shots[i]
		var position: Vector2 = shot["pos"]
		position += Vector2(shot["vel"]) * delta
		shot["ttl"] = float(shot["ttl"]) - delta
		var consumed := float(shot["ttl"]) <= 0.0 or not walkable_cell(position_cell(position))
		if not consumed:
			for j in range(enemies.size() - 1, -1, -1):
				var enemy_pos: Vector2 = enemies[j]["pos"]
				var radius := 24.0 if enemies[j]["type"] == "boss" else 16.0
				if position.distance_to(enemy_pos) < radius:
					damage_enemy(j, int(shot["damage"]))
					consumed = true
					break
		if consumed:
			shots.remove_at(i)
		else:
			shot["pos"] = position
			shots[i] = shot
	for i in range(enemy_shots.size() - 1, -1, -1):
		var ball: Dictionary = enemy_shots[i]
		var pos: Vector2 = ball["pos"]
		pos += Vector2(ball["vel"]) * delta
		ball["ttl"] = float(ball["ttl"]) - delta
		var expired := float(ball["ttl"]) <= 0.0 or not walkable_cell(position_cell(pos))
		if pos.distance_to(hero_pos) < 19.0:
			damage_hero(int(ball["damage"]))
			expired = true
		if expired:
			enemy_shots.remove_at(i)
		else:
			ball["pos"] = pos
			enemy_shots[i] = ball

func auto_attack() -> void:
	var target_index := -1
	var best_distance := 232.0
	for i in range(enemies.size()):
		var dist := hero_pos.distance_to(Vector2(enemies[i]["pos"]))
		if dist < best_distance:
			best_distance = dist
			target_index = i
	if target_index == -1:
		return
	var direction := (Vector2(enemies[target_index]["pos"]) - hero_pos).normalized()
	shots.append({"pos": hero_pos, "vel": direction * 480.0, "damage": attack_damage, "ttl": 0.75})

func damage_enemy(index: int, amount: int) -> void:
	if index < 0 or index >= enemies.size():
		return
	var enemy: Dictionary = enemies[index]
	enemy["hp"] = float(enemy["hp"]) - float(amount)
	var pos: Vector2 = enemy["pos"]
	make_floating(pos + Vector2(-13, -20), "-%d" % amount, GOLD)
	if float(enemy["hp"]) <= 0.0:
		var boss: bool = enemy["type"] == "boss"
		enemies.remove_at(index)
		kills += 1
		run_fragments += 5 if boss else 1
		mana = min(max_mana, mana + (18.0 if boss else 7.0))
		gain_xp(42 if boss else 10)
	else:
		enemies[index] = enemy

func damage_hero(amount: int) -> void:
	if invulnerable > 0.0 or phase != "playing":
		return
	var final_amount := maxi(1, amount - armor)
	hp = maxf(0.0, hp - float(final_amount))
	invulnerable = 0.65
	hit_flash = 0.22
	make_floating(hero_pos + Vector2(-8, -26), "-%d" % final_amount, HP_COLOR)
	if hp <= 0.0:
		end_run(false)

func gain_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_needed:
		xp -= xp_needed
		level += 1
		xp_needed = int(float(xp_needed) * 1.35) + 6
		max_hp += 5.0
		hp = minf(max_hp, hp + 12.0)
		make_floating(hero_pos + Vector2(-35, -53), "NÍVEL %d" % level, MANA_COLOR)
	world.hero_level = level
	world.hero_xp = xp
	world.hero_xp_needed = xp_needed
	world.save()

func update_traps(delta: float) -> void:
	for i in range(traps.size() - 1, -1, -1):
		var trap: Dictionary = traps[i]
		trap["ttl"] = float(trap["ttl"]) - delta
		if float(trap["ttl"]) <= 0.0 or int(trap["charges"]) <= 0:
			traps.remove_at(i)
			continue
		trap["cooldown"] = maxf(0.0, float(trap["cooldown"]) - delta)
		if float(trap["cooldown"]) <= 0.0:
			for j in range(enemies.size() - 1, -1, -1):
				if position_cell(Vector2(enemies[j]["pos"])) == trap["cell"]:
					var affected: Dictionary = enemies[j]
					affected["slow"] = 2.4
					enemies[j] = affected
					damage_enemy(j, rune_damage)
					trap["charges"] = int(trap["charges"]) - 1
					trap["cooldown"] = 0.8
					break
		if int(trap["charges"]) <= 0:
			traps.remove_at(i)
		else:
			traps[i] = trap

func update_hazards(delta: float) -> void:
	hazard_phase = fmod(hazard_phase + delta, 3.5)
	hazard_damage_timer = maxf(0.0, hazard_damage_timer - delta)
	if hazard_phase > 2.15 and hazards.has(position_cell(hero_pos)) and hazard_damage_timer <= 0.0:
		damage_hero(10)
		hazard_damage_timer = 0.75

func update_texts(delta: float) -> void:
	for i in range(texts.size() - 1, -1, -1):
		var effect: Dictionary = texts[i]
		effect["ttl"] = float(effect["ttl"]) - delta
		if float(effect["ttl"]) <= 0.0:
			texts.remove_at(i)
		else:
			effect["pos"] = Vector2(effect["pos"]) + Vector2(0.0, -33.0 * delta)
			texts[i] = effect

func make_floating(at: Vector2, msg: String, color: Color) -> void:
	texts.append({"pos": at, "text": msg, "color": color, "ttl": 0.85})

func update_spawns(delta: float) -> void:
	if room_finished:
		finish_timer -= delta
		if finish_timer <= 0.0:
			finish_room()
		return
	if spawn_remaining > 0:
		spawn_timer -= delta
		if spawn_timer <= 0.0:
			spawn_enemy()
			spawn_remaining -= 1
			spawn_timer = 1.25 if room < 4 else 0.98
	if spawn_remaining == 0 and enemies.is_empty():
		room_finished = true
		finish_timer = 1.75
		room_banner = "SALA CONCLUÍDA"
		banner_time = 2.1

func finish_room() -> void:
	if room >= FINAL_ROOM:
		end_run(true)
		return
	if room == 2:
		world.activate_checkpoint(3)
	elif room == 4:
		world.activate_checkpoint(5)
	phase = "choice"
	show_upgrade_choice()

func show_upgrade_choice() -> void:
	var root := create_overlay()
	panel(root, Rect2(35, 205, 470, 580))
	make_label(root, Vector2(65, 238), Vector2(410, 67), "SALA %d CONCLUÍDA" % room, 29, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	make_label(root, Vector2(67, 311), Vector2(406, 49), "Escolha uma melhoria para continuar.", 18, LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	var choices := ["poder", "vida", "ritual", "passos", "mana", "foco", "escudo"]
	choices.shuffle()
	for i in range(3):
		var chosen: String = choices[i]
		make_button(root, Vector2(76, 395 + i * 105), Vector2(388, 81), upgrade_description(chosen), Callable(self, "select_upgrade").bind(chosen))

func upgrade_description(kind: String) -> String:
	match kind:
		"poder": return "LÂMINA ASTRAL  |  Dano +5"
		"vida": return "CORAÇÃO RÚNICO  |  Vida +25"
		"ritual": return "ARMADILHEIRO  |  Runas +12 dano"
		"passos": return "PASSOS DE VENTO  |  Velocidade +20"
		"mana": return "NASCENTE ARCANA  |  Mana +30"
		"foco": return "DISPARO RÁPIDO  |  Ataques mais rápidos"
		"escudo": return "PELE DE PEDRA  |  Defesa +3"
	return "MELHORIA"

func select_upgrade(kind: String) -> void:
	match kind:
		"poder": attack_damage += 5
		"vida":
			max_hp += 25.0
			hp = minf(max_hp, hp + 45.0)
		"ritual": rune_damage += 12
		"passos": move_speed += 20.0
		"mana":
			max_mana += 30.0
			mana = max_mana
		"foco": attack_period = maxf(0.26, attack_period - 0.09)
		"escudo": armor += 3
	room += 1
	phase = "playing"
	clear_overlay()
	start_room()

func end_run(victory: bool) -> void:
	if phase == "result":
		return
	phase = "result"
	var bonus := 20 if victory else 0
	permanent_fragments += run_fragments + bonus
	best_room = maxi(best_room, room)
	if victory:
		wins += 1
		world.mark_chapter_complete()
	else:
		world.add_history("A expedição foi interrompida no andar %d." % room)
		world.save()
	save_game()
	var root := create_overlay()
	panel(root, Rect2(32, 143, 476, 727))
	var title := "O CURADOR CAIU" if victory else "EXPEDIÇÃO INTERROMPIDA"
	make_label(root, Vector2(63, 171), Vector2(414, 84), title, 26, GOLD if victory else HP_COLOR, HORIZONTAL_ALIGNMENT_CENTER)
	make_label(root, Vector2(72, 265), Vector2(396, 139), "Andar: %d de %d   |   Nível: %d\nInimigos derrotados: %d\nFragmentos recebidos: %d" % [room, FINAL_ROOM, level, kills, run_fragments + bonus], 19, LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	var outcome := world.get_epilogue() if victory else "Suas decisões continuam registradas. O mundo avançará quando você iniciar outra expedição. Você poderá retornar a um marco já alcançado."
	make_label(root, Vector2(72, 417), Vector2(396, 187), outcome, 18, Color("#d9e2fc"), HORIZONTAL_ALIGNMENT_CENTER)
	make_button(root, Vector2(92, 646), Vector2(356, 64), "NOVA EXPEDIÇÃO", Callable(self, "start_run"))
	make_button(root, Vector2(92, 736), Vector2(356, 62), "VOLTAR AO MENU", Callable(self, "show_menu"), true)
	update_hud()

func toggle_rune() -> void:
	if phase != "playing":
		return
	if mana < 30.0:
		room_banner = "MANA INSUFICIENTE"
		banner_time = 1.3
		return
	rune_targeting = not rune_targeting
	update_hud()

func try_place_rune(at: Vector2) -> void:
	if phase != "playing" or not rune_targeting:
		return
	var cell := position_cell(at)
	if not walkable_cell(cell):
		return
	if mana < 30.0:
		return
	for rune in traps:
		if rune["cell"] == cell:
			return
	if traps.size() >= 3:
		traps.remove_at(0)
	traps.append({"cell": cell, "ttl": 15.0, "charges": 3, "cooldown": 0.0})
	mana -= 30.0
	rune_targeting = false
	room_banner = "RUNA COLOCADA"
	banner_time = 0.9
	update_hud()

func cast_pulse() -> void:
	if phase != "playing":
		return
	if mana < 55.0 or pulse_cooldown > 0.0:
		room_banner = "PULSO INDISPONÍVEL"
		banner_time = 1.1
		return
	mana -= 55.0
	pulse_cooldown = 7.0
	for i in range(enemies.size() - 1, -1, -1):
		var pos: Vector2 = enemies[i]["pos"]
		if pos.distance_to(hero_pos) <= 143.0:
			var outward := (pos - hero_pos).normalized()
			var retreat := pos + outward * 67.0
			if can_move_to(retreat, 18.0):
				var foe: Dictionary = enemies[i]
				foe["pos"] = retreat
				enemies[i] = foe
			damage_enemy(i, attack_damage + 21)
	room_banner = "PULSO ARCANO!"
	banner_time = 0.9
	update_hud()

func update_hud() -> void:
	var in_game := phase == "playing"
	status_label.visible = in_game
	instruction_label.visible = in_game
	rune_button.visible = in_game
	pulse_button.visible = in_game
	if not in_game:
		return
	status_label.text = "ANDAR %d/%d    DIA %d    NÍVEL %d" % [room, FINAL_ROOM, world.day, level]
	instruction_label.text = "Toque no chão para pôr a runa" if rune_targeting else "Mova-se, ataque automaticamente e evite os espinhos"
	rune_button.text = "CANCELAR" if rune_targeting else "RUNA (30)"
	pulse_button.text = "PULSO %.0fs" % pulse_cooldown if pulse_cooldown > 0.0 else "PULSO (55)"
	rune_button.disabled = mana < 30.0 and not rune_targeting
	pulse_button.disabled = mana < 55.0 or pulse_cooldown > 0.0

func _input(event: InputEvent) -> void:
	if phase != "playing":
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.y > 810.0 and event.position.x < 300.0 and joystick_touch == -1:
				joystick_touch = event.index
				set_joystick(event.position)
			elif event.position.y > MAP_Y and event.position.y < MAP_Y + float(ROWS) * CELL:
				try_place_rune(event.position)
		elif event.index == joystick_touch:
			joystick_touch = -1
			joystick_dir = Vector2.ZERO
	elif event is InputEventScreenDrag:
		if event.index == joystick_touch:
			set_joystick(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if event.position.y > 810.0 and event.position.x < 300.0:
				mouse_joystick = true
				set_joystick(event.position)
			elif event.position.y > MAP_Y and event.position.y < MAP_Y + float(ROWS) * CELL:
				try_place_rune(event.position)
		else:
			mouse_joystick = false
			if joystick_touch == -1:
				joystick_dir = Vector2.ZERO
	elif event is InputEventMouseMotion and mouse_joystick:
		set_joystick(event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			cast_pulse()
		elif event.keycode == KEY_E:
			toggle_rune()

func set_joystick(finger: Vector2) -> void:
	var origin := Vector2(132, 871)
	joystick_dir = (finger - origin) / 65.0
	if joystick_dir.length_squared() > 1.0:
		joystick_dir = joystick_dir.normalized()

func load_game() -> void:
	var save := ConfigFile.new()
	if save.load(SAVE_PATH) != OK:
		return
	permanent_fragments = maxi(0, int(save.get_value("perfil", "fragmentos", 0)))
	meta_power = maxi(0, int(save.get_value("perfil", "poder", 0)))
	meta_vigor = maxi(0, int(save.get_value("perfil", "vigor", 0)))
	best_room = maxi(0, int(save.get_value("perfil", "melhor_sala", 0)))
	wins = maxi(0, int(save.get_value("perfil", "vitorias", 0)))

func save_game() -> void:
	var save := ConfigFile.new()
	save.set_value("perfil", "fragmentos", permanent_fragments)
	save.set_value("perfil", "poder", meta_power)
	save.set_value("perfil", "vigor", meta_vigor)
	save.set_value("perfil", "melhor_sala", best_room)
	save.set_value("perfil", "vitorias", wins)
	save.save(SAVE_PATH)

func _draw() -> void:
	draw_rect(Rect2(0, 0, SCREEN_W, SCREEN_H), BG)
	for index in range(54):
		var star_pos := Vector2(float(13 + (index * 83) % 519), float(27 + (index * 127) % 905))
		var twinkle := 0.20 + 0.18 * (sin(elapsed * 1.2 + float(index)) + 1.0)
		draw_circle(star_pos, 1.0 if index % 4 != 0 else 1.8, Color(0.70, 0.75, 1.0, twinkle))
	if phase == "menu":
		return
	draw_dungeon()
	draw_traps()
	draw_magic()
	draw_enemies()
	draw_hero()
	draw_floating()
	draw_game_hud()

func draw_dungeon() -> void:
	draw_rect(Rect2(MAP_X - 7, MAP_Y - 7, COLS * CELL + 14, ROWS * CELL + 14), Color("#4d496c"))
	for row in range(ROWS):
		for col in range(COLS):
			var tile := Vector2i(col, row)
			var top_left := Vector2(MAP_X + col * CELL, MAP_Y + row * CELL)
			var is_wall := not walkable_cell(tile)
			if is_wall:
				draw_rect(Rect2(top_left + Vector2(1, 1), Vector2(CELL - 2, CELL - 2)), Color("#3b3b5a"))
				draw_rect(Rect2(top_left + Vector2(5, 5), Vector2(CELL - 10, 8)), Color("#575575"))
				draw_line(top_left + Vector2(5, CELL - 6), top_left + Vector2(CELL - 7, CELL - 6), Color("#24243b"), 2.0)
			else:
				var floor_color := Color("#242b47") if (row + col) % 2 == 0 else Color("#202740")
				draw_rect(Rect2(top_left + Vector2.ONE, Vector2(CELL - 2, CELL - 2)), floor_color)
				draw_line(top_left + Vector2(7, CELL - 6), top_left + Vector2(22, CELL - 6), Color("#2f3551"), 1.0)
				if hazards.has(tile):
					var active := hazard_phase > 2.15
					var spike_color := Color("#ef748e") if active else Color("#72526c")
					for k in range(3):
						var tri := PackedVector2Array([top_left + Vector2(10 + k * 14, 37), top_left + Vector2(17 + k * 14, 17), top_left + Vector2(24 + k * 14, 37)])
						draw_colored_polygon(tri, spike_color)
	if rune_targeting:
		draw_rect(Rect2(MAP_X + CELL, MAP_Y + CELL, CELL * 7, CELL * 10), Color(0.35, 0.22, 0.8, 0.13))

func draw_traps() -> void:
	for trap in traps:
		var p := cell_center(trap["cell"])
		var alpha := 0.58 + 0.27 * sin(elapsed * 6.0)
		draw_circle(p, 22.0, Color(0.48, 0.36, 1.0, alpha * 0.24))
		draw_arc(p, 20.0, 0.0, TAU, 24, Color(0.63, 0.53, 1.0, alpha), 2.0)
		draw_line(p + Vector2(-12, 0), p + Vector2(12, 0), ACCENT, 2.0)
		draw_line(p + Vector2(0, -12), p + Vector2(0, 12), ACCENT, 2.0)
		draw_arc(p, 9.0, elapsed, elapsed + PI * 1.5, 12, GOLD, 2.0)

func draw_magic() -> void:
	for shot in shots:
		var p: Vector2 = shot["pos"]
		draw_circle(p, 10.0, Color(0.40, 0.87, 1.0, 0.18))
		draw_circle(p, 5.0, MANA_COLOR)
	for shot in enemy_shots:
		var p: Vector2 = shot["pos"]
		draw_circle(p, 9.0, Color(0.95, 0.25, 0.52, 0.16))
		draw_circle(p, 5.0, Color("#ed6aab"))

func draw_enemies() -> void:
	for foe in enemies:
		var p: Vector2 = foe["pos"]
		var enemy_type: String = foe["type"]
		var bob := sin(elapsed * 4.0 + p.x) * 2.0
		if enemy_type == "slime":
			draw_circle(p + Vector2(0, bob), 17.0, Color("#47beaa"))
			draw_circle(p + Vector2(-5, -4 + bob), 2.5, BG)
			draw_circle(p + Vector2(6, -4 + bob), 2.5, BG)
		elif enemy_type == "golem":
			draw_rect(Rect2(p - Vector2(17, 16), Vector2(34, 32)), Color("#c59b63"))
			draw_rect(Rect2(p - Vector2(12, 10), Vector2(24, 9)), Color("#7b613f"))
			draw_circle(p + Vector2(-6, -4), 2.5, HP_COLOR)
			draw_circle(p + Vector2(6, -4), 2.5, HP_COLOR)
		elif enemy_type == "shade":
			var points := PackedVector2Array([p + Vector2(0, -20 + bob), p + Vector2(18, bob), p + Vector2(0, 21 + bob), p + Vector2(-18, bob)])
			draw_colored_polygon(points, Color("#a47aef"))
			draw_circle(p + Vector2(-5, -2 + bob), 2.5, Color.WHITE)
			draw_circle(p + Vector2(5, -2 + bob), 2.5, Color.WHITE)
		else:
			draw_circle(p, 30.0, Color(0.61, 0.24, 0.92, 0.20))
			draw_arc(p, 28.0, elapsed * 0.8, TAU + elapsed * 0.8, 36, ACCENT, 3.0)
			var diamond := PackedVector2Array([p + Vector2(0, -26), p + Vector2(24, 0), p + Vector2(0, 27), p + Vector2(-24, 0)])
			draw_colored_polygon(diamond, Color("#8b5ac7"))
			draw_circle(p + Vector2(-9, 0), 4.0, GOLD)
			draw_circle(p + Vector2(9, 0), 4.0, GOLD)
		var width := 45.0 if enemy_type == "boss" else 33.0
		var bar_rect := Rect2(p.x - width / 2.0, p.y - (40.0 if enemy_type == "boss" else 26.0), width, 5.0)
		draw_rect(bar_rect, Color("#15172a"))
		draw_rect(Rect2(bar_rect.position, Vector2(width * (float(foe["hp"]) / float(foe["max_hp"])), 5.0)), HP_COLOR)

func draw_hero() -> void:
	var alpha := 0.45 if invulnerable > 0.0 and sin(elapsed * 25.0) > 0.0 else 1.0
	draw_circle(hero_pos, 27.0, Color(0.36, 0.65, 1.0, 0.13))
	var cloak := PackedVector2Array([hero_pos + Vector2(0, -20), hero_pos + Vector2(17, 21), hero_pos + Vector2(0, 13), hero_pos + Vector2(-17, 21)])
	draw_colored_polygon(cloak, Color(0.33, 0.54, 0.93, alpha))
	draw_circle(hero_pos + Vector2(0, -7), 11.0, Color(0.91, 0.80, 0.67, alpha))
	draw_circle(hero_pos + Vector2(-4, -9), 1.6, BG)
	draw_circle(hero_pos + Vector2(4, -9), 1.6, BG)
	draw_line(hero_pos + facing * 6.0, hero_pos + facing * 27.0, Color(0.74, 0.94, 1.0, alpha), 4.0)
	if hit_flash > 0.0:
		draw_rect(Rect2(0, 0, SCREEN_W, SCREEN_H), Color(0.8, 0.1, 0.25, 0.08))

func draw_floating() -> void:
	for message in texts:
		var p: Vector2 = message["pos"]
		var color: Color = message["color"]
		color.a = minf(1.0, float(message["ttl"]) / 0.35)
		draw_string(ThemeDB.fallback_font, p, String(message["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, color)

func draw_game_hud() -> void:
	if phase != "playing":
		return
	draw_rect(Rect2(28, 83, 232, 15), Color("#23223a"))
	draw_rect(Rect2(28, 83, 232 * hp / max_hp, 15), HP_COLOR)
	draw_rect(Rect2(283, 83, 229, 15), Color("#23223a"))
	draw_rect(Rect2(283, 83, 229 * mana / max_mana, 15), MANA_COLOR)
	draw_string(ThemeDB.fallback_font, Vector2(29, 76), "VIDA %d / %d" % [ceili(hp), ceili(max_hp)], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, LIGHT)
	draw_string(ThemeDB.fallback_font, Vector2(284, 76), "MANA %d" % ceili(mana), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, LIGHT)
	draw_rect(Rect2(28, 107, 484, 5), Color("#23223a"))
	draw_rect(Rect2(28, 107, 484.0 * float(xp) / float(xp_needed), 5), GOLD)
	if banner_time > 0.0:
		draw_rect(Rect2(65, 463, 410, 64), Color(0.08, 0.10, 0.22, 0.78))
		draw_string(ThemeDB.fallback_font, Vector2(83, 502), room_banner, HORIZONTAL_ALIGNMENT_CENTER, 374, 23, GOLD)
	# O controle analógico aparece também com teclado / mouse para facilitar os testes no PC.
	var joystick_base := Vector2(132, 871)
	draw_circle(joystick_base, 73.0, Color(0.18, 0.22, 0.38, 0.75))
	draw_arc(joystick_base, 72.0, 0.0, TAU, 48, Color(0.45, 0.49, 0.67, 0.8), 3.0)
	draw_circle(joystick_base + joystick_dir * 48.0, 30.0, Color("#9b88d1"))
	draw_circle(joystick_base + joystick_dir * 48.0, 23.0, Color("#62568f"))
