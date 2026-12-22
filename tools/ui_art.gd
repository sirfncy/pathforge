extends SceneTree
## Bakes the plates of the interface (see UiTheme.PLATES) into assets/ui/plates.png:
##   godot --path . --script tools/ui_art.gd      (needs a window; then --import)

func _initialize() -> void:
	var viewport := SubViewport.new()
	viewport.size = UiTheme.art_size()
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	for id in UiTheme.PLATES:
		var spec: Dictionary = UiTheme.PLATES[id]
		var spot := UiTheme.art_rect(id)
		var rect := ColorRect.new()
		rect.position = spot.position
		rect.size = spot.size
		var mat := ShaderMaterial.new()
		mat.shader = load("res://tools/ui_art.gdshader")
		for key in spec:
			if key not in ["keep", "tiled"]:
				mat.set_shader_parameter(key, spec[key])
		if spec.get("tiled", false):  # the middle repeats: so must its grain
			mat.set_shader_parameter("period", spec.size - Vector2.ONE * 2.0 * spec.keep)
		rect.material = mat
		viewport.add_child(rect)
	await process_frame
	RenderingServer.force_draw(false)
	var path := "res://assets/ui/plates.png"
	print(path, " ", error_string(viewport.get_texture().get_image().save_png(path)))
	quit()
