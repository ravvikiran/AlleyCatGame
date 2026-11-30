extends Node
## VisualFactory - Creates visual nodes for game entities.
## Uses AssetLoader to load real sprites when available.
## Falls back to procedural colored shapes when no assets exist.

# Preloaded procedural visual scripts
var _script_cat: GDScript
var _script_dog: GDScript
var _script_spider: GDScript
var _script_mouse: GDScript
var _script_bird: GDScript
var _script_broom: GDScript


func _ready() -> void:
	# Preload all procedural visual scripts safely
	_script_cat = _safe_load("res://scripts/visuals/procedural_cat.gd")
	_script_dog = _safe_load("res://scripts/visuals/procedural_dog.gd")
	_script_spider = _safe_load("res://scripts/visuals/procedural_spider.gd")
	_script_mouse = _safe_load("res://scripts/visuals/procedural_mouse.gd")
	_script_bird = _safe_load("res://scripts/visuals/procedural_bird.gd")
	_script_broom = _safe_load("res://scripts/visuals/procedural_broom.gd")


func _safe_load(path: String) -> GDScript:
	if ResourceLoader.exists(path):
		return load(path) as GDScript
	push_warning("VisualFactory: Script not found: %s" % path)
	return null


# --- Character Visuals ---

## Target on-screen height (px) for characters so different-sized source art matches.
const CHARACTER_TARGET_HEIGHT: float = 64.0
const ENTITY_TARGET_HEIGHT: float = 44.0


func create_freddy_visual() -> Node2D:
	## Create Freddy's visual. Uses real sprite if available, otherwise procedural cat shape.
	return create_character_visual("freddy", Color(0, 1, 1, 1))


func create_character_visual(character_id: String, fallback_color: Color) -> Node2D:
	## Create an animated character (Freddy, Felicia) from a SpriteFrames resource,
	## falling back to a single texture then a procedural cat shape.

	# Try SpriteFrames resource (animated)
	var sprite_frames := AssetLoader.load_character_spriteframes(character_id)
	# A SpriteFrames file can load even when the PNGs it points to are missing or
	# not imported. Its frames are then empty and the character is INVISIBLE, so
	# treat "no drawable first frame" as missing art and use the fallbacks below.
	if sprite_frames and not _has_drawable_frame(sprite_frames):
		sprite_frames = null
	if sprite_frames:
		var sprite := AnimatedSprite2D.new()
		sprite.sprite_frames = sprite_frames
		if sprite_frames.has_animation("idle"):
			sprite.play("idle")
		else:
			var anims := sprite_frames.get_animation_names()
			if anims.size() > 0:
				sprite.play(anims[0])
		_scale_to_height(sprite, _spriteframes_height(sprite_frames), CHARACTER_TARGET_HEIGHT)
		return sprite

	# Try single texture
	var texture := AssetLoader.load_character_texture(character_id, "idle")
	if texture:
		var sprite := Sprite2D.new()
		sprite.texture = texture
		_scale_to_height(sprite, texture.get_height(), CHARACTER_TARGET_HEIGHT)
		return sprite

	# Procedural placeholder: cat-shaped
	return _create_procedural_node(_script_cat, fallback_color, Vector2(40, 60))


func create_entity_visual(entity_id: String, fallback_color: Color, fallback_size: Vector2) -> Node2D:
	## Generic entity visual loader.
	
	# Try real texture
	var texture := AssetLoader.load_entity_texture(entity_id)
	if texture:
		var sprite := Sprite2D.new()
		sprite.texture = texture
		# Scale small pixel tiles up to match intended entity size
		var target_h: float = maxf(fallback_size.y, ENTITY_TARGET_HEIGHT)
		_scale_to_height(sprite, texture.get_height(), target_h)
		return sprite

	# Try scene
	var scene := AssetLoader.load_scene("sprites/entities/%s.tscn" % entity_id.to_lower())
	if scene:
		var instance = scene.instantiate()
		if instance is Node2D:
			return instance
		instance.queue_free()

	# Procedural fallback based on entity type
	var script: GDScript = null
	match entity_id.to_lower():
		"dog", "running_dog", "sleeping_dog":
			script = _script_dog
		"spider":
			script = _script_spider
		"mouse":
			script = _script_mouse
		"bird":
			script = _script_bird
		"broom", "magic_broom":
			script = _script_broom

	if script:
		return _create_procedural_node(script, fallback_color, fallback_size)

	# Ultimate fallback: colored rectangle
	return _create_colored_rect(fallback_color, fallback_size)


func create_environment_visual(env_name: String, fallback_color: Color, fallback_size: Vector2) -> Node2D:
	## Environment piece visual.
	var texture := AssetLoader.load_environment_texture(env_name)
	if texture:
		var sprite := Sprite2D.new()
		sprite.texture = texture
		# Scale environment art to requested footprint (match width for tiles/platforms)
		if fallback_size.x > 0 and texture.get_width() > 0:
			sprite.scale = Vector2.ONE * (fallback_size.x / float(texture.get_width()))
		return sprite

	# Fallback: colored rect
	return _create_colored_rect(fallback_color, fallback_size)


func create_ui_visual(element_name: String, fallback_color: Color, fallback_size: Vector2) -> Control:
	## UI element visual.
	var texture := AssetLoader.load_ui_texture(element_name)
	if texture:
		var tex_rect := TextureRect.new()
		tex_rect.texture = texture
		tex_rect.custom_minimum_size = fallback_size
		return tex_rect

	var rect := ColorRect.new()
	rect.color = fallback_color
	rect.custom_minimum_size = fallback_size
	rect.size = fallback_size
	return rect


# --- Internal Helpers ---

func _create_procedural_node(script: GDScript, color: Color, size: Vector2) -> Node2D:
	## Create a Node2D with a procedural drawing script attached.
	var node := Node2D.new()
	if script:
		node.set_script(script)
	node.set_meta("color", color)
	node.set_meta("size", size)
	return node


func _create_colored_rect(color: Color, size: Vector2) -> Node2D:
	## Simple colored rectangle as ultimate fallback.
	var container := Node2D.new()
	var rect := ColorRect.new()
	rect.color = color
	rect.size = size
	rect.position = -size / 2.0
	container.add_child(rect)
	return container


func _has_drawable_frame(frames: SpriteFrames) -> bool:
	for anim in frames.get_animation_names():
		if frames.get_frame_count(anim) > 0 and frames.get_frame_texture(anim, 0) != null:
			return true
	return false


func _scale_to_height(node: Node2D, source_height: float, target_height: float) -> void:
	## Uniformly scale a sprite so its source pixel height matches target on-screen height.
	if source_height <= 0:
		return
	var factor: float = target_height / source_height
	node.scale = Vector2(factor, factor)


func _spriteframes_height(frames: SpriteFrames) -> float:
	## Return the pixel height of the first frame of a SpriteFrames resource.
	var names := frames.get_animation_names()
	if names.size() == 0:
		return 32.0
	var anim: String = "idle" if frames.has_animation("idle") else names[0]
	if frames.get_frame_count(anim) == 0:
		return 32.0
	var tex := frames.get_frame_texture(anim, 0)
	if tex:
		return float(tex.get_height())
	return 32.0
