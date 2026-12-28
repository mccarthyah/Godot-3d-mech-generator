extends SceneTree
const Forge = preload("res://addons/character_forge/api.gd")
var failures := 0
var defeats := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, explanation: String) -> void:
	if not condition:
		failures += 1
		push_error(explanation)


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	for invalid in [null, {}, {"kind":"alien","id":"../villain"},
			{"id":"a","kind":"mech","seed":-1},
			{"id":"a","kind":"character","overrides":{"height":NAN}},
			{"id":"a","kind":"creature","overrides":{"attachments":[{"kind":88}]}},
			{"id":"a","kind":"alien","overrides":{"form":"bogus"}},
			{"id":"a","kind":"character","role":"unknown"},
			{"id":"a","kind":"alien","seed":22,"preset":"Glass mantis"},
			{"id":"a","kind":"alien","overrides":{"colors":[1,2,3,4]}}]:
		_check(not Forge.validate(invalid).is_empty(),"Invalid spec passed %s" % [invalid])
	var catalog := Forge.catalog()
	for kind in catalog.kinds:
		var seeded := {"id":"Seeded","kind":kind,"seed":712}
		var look := Forge.Actor.resolve(seeded)
		_check(look == Forge.Actor.resolve(seeded),"Seed changed " + kind)
		for preset in catalog.kinds[kind].presets:
			var spec := {"id":"Example","kind":kind,"preset":preset}
			_check(Forge.validate(spec) == "", "Invalid preset "+preset)
			_check(not Forge.Actor.resolve(spec).is_empty(), "Missing preset "+preset)
	var last_hp := 0.0
	var last_speed := INF
	for kit in ["Runner", "Trooper", "Breacher", "Warden", "Titan"]:
		var stats: Dictionary = catalog.kinds.character.enemy_defaults[kit]
		var spec := {"id":"Guard","kind":"character","role":"enemy","preset":kit}
		var enemy := Forge.spawn(world,spec)
		_check(enemy.health == stats.health and enemy.speed == stats.speed, "Enemy defaults " + kit)
		_check(enemy.health > last_hp and enemy.speed < last_speed, "Enemy progression " + kit)
		_check(enemy.appearance.armor == kit.to_lower() and enemy.appearance.hat == kit.to_lower(), "Gear " + kit)
		_check(enemy.play("attack"), "Attack " + kit)
		last_hp = enemy.health
		last_speed = enemy.speed
		enemy.free()
	var custom_enemy := Forge.spawn(world,{"id":"Heavy","kind":"character","preset":"Titan",
		"role":"enemy","health":210,"speed":4.75})
	_check(custom_enemy.health == 210 and custom_enemy.speed == 4.75,"Explicit stats ignored")
	custom_enemy.free()
	var friendly := Forge.spawn(world,{"id":"Guard","kind":"character","preset":"Titan","role":"ally"})
	_check(friendly.health == 100 and friendly.speed == 4.0, "Enemy defaults leaked to ally")
	friendly.free()
	var roster: Array = JSON.parse_string(FileAccess.get_file_as_string("res://addons/character_forge/roster.json"))
	for spec in roster:
		_check(Forge.validate(spec).is_empty(),"Invalid example")
		var path := "user://forge_%d_%s.tscn" % [OS.get_process_id(),spec.id]
		_check(Forge.save_scene(spec,path) == OK,"Save")
		_check(Forge.save_scene(spec,path) == ERR_ALREADY_EXISTS,"Overwrite guard")
		var packed := load(path) as PackedScene
		var actor := packed.instantiate()
		world.add_child(actor)
		await process_frame
		_check(actor is CharacterBody3D and actor.get_node("Collider").shape is CapsuleShape3D,"Missing collider")
		_check(actor.is_in_group("forge_"+spec.role),"Role missing")
		_check(actor.model.find_children("*","MeshInstance3D",true,false).size() > 0,"Missing model "+spec.kind)
		_check(actor.play("move") and actor.play("attack") and actor.play("idle"),"Actions "+spec.kind)
		_check(not actor.play("missing"),"Unknown action")
		if spec.kind == "mech":
			_check(actor.set_form("vehicle") and actor.set_form("spaceship") and actor.set_form("mech"),"Conversion")
			_check(actor.appearance.wings == 2,"Mech options")
		if spec.kind == "character":
			_check(actor.model.params.is_natural() and actor.model.params.armor == "recon","Soldier")
		if spec.kind == "alien":
			_check(actor.model.limbs.size() == 6,"Insect")
		if spec.kind == "creature":
			_check(actor.appearance.surface == 4,"Creature fur")
		actor.defeated.connect(func(): defeats += 1)
		actor.take_damage(10000)
		actor.take_damage(10)
		_check(actor.health == 0.0,"Damage")
		actor.free()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_check(defeats == roster.size(),"Duplicate defeat")
	var custom := {"id":"Scout","kind":"creature","overrides":{"archetype":"Dragon","surface":"Scales"}}
	var scout := Forge.spawn(world,custom,Vector3(2,0,5))
	_check(scout.position == Vector3(2,0,5) and scout.play("Fly"),"Spawn organic dragon")
	await process_frame
	world.free()
	await process_frame
	print("Character Forge checks: %d failures" % failures)
	quit(int(failures > 0))
