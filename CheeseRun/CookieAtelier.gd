extends VBoxContainer

signal recipe_applied(recipe: String, flavors: Array)
signal view_changed(active: bool)
signal return_requested(world_position: Vector3)
const Stack := preload("res://CookieStack.gd")
var editor := LineEdit.new()
var use_recipe := Button.new()
var feedback := Label.new()
var viewport: SubViewport
var _preview_container: SubViewportContainer
var _return_button: Button
var world_mounted := false
var view_active := false
var stage := preload("res://WorkshopKitchen.gd").new()
var preview := Node3D.new()
var reversed_view := false
var make_model: Callable
var ui_font: Font
var flavors: Array = []
var recipe := ""
var first := OptionButton.new()
var second := OptionButton.new()
var dual := CheckButton.new()
var cream_layer := OptionButton.new()
var updating := false
var build_id := 0
var layer_tweens: Array[Tween] = []
var animate_all := true
var added_from := -1

func setup(font: Font, loader: Callable, world_parent: Node3D = null) -> void:
	if make_model.is_valid():
		if world_parent != null:
			mount_world(world_parent)
		return
	ui_font = font
	make_model = loader
	var header := HBoxContainer.new()
	add_child(header)
	label(header,"厨房装配台",true)
	header.add_child(button("翻面",func():
		reversed_view = not reversed_view
		stage.frame_stack(Stack.thickness(recipe) if Stack.valid(recipe) else 0.0,reversed_view)))
	_return_button = button("返回桌边", exit_view)
	header.add_child(_return_button)
	_return_button.hide()
	if world_parent == null:
		_preview_container = SubViewportContainer.new()
		_preview_container.custom_minimum_size = Vector2(458,202)
		_preview_container.stretch = true
		_preview_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_preview_container)
		viewport = SubViewport.new()
		viewport.own_world_3d = true
		viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
		_preview_container.add_child(viewport)
		viewport.add_child(stage)
	stage.setup(loader, world_parent == null)
	stage.layer_root.add_child(preview)
	if world_parent != null:
		mount_world(world_parent)
	var row := HBoxContainer.new()
	add_child(row)
	for entry: Array in [["奶","奶娃饼干"],["利","奶油"],["奥","原版饼干"]]:
		var add := button("%s · %s" % entry,insert_layer.bind(entry[0]))
		add.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(add)
	row.add_child(button("撤一层",undo_layer))
	var options := HBoxContainer.new()
	add_child(options)
	cream_layer.add_theme_font_override("font",font)
	cream_layer.get_popup().add_theme_font_override("font",font)
	cream_layer.focus_mode = FOCUS_NONE
	options.add_child(cream_layer)
	for option in [first,second]:
		for flavor in Stack.FLAVORS:
			var swatch:=Image.create(16,16,false,Image.FORMAT_RGBA8)
			swatch.fill(Color.TRANSPARENT)
			for y in 16:
				for x in 16:
					if Vector2(x-7.5,y-7.5).length()<6.8:
						swatch.set_pixel(x,y,Stack.FLAVORS[flavor].lerp(Stack.RIBBON[flavor],maxf(0,float(y-6)/18)))
			option.add_icon_item(ImageTexture.create_from_image(swatch),flavor)
		option.add_theme_font_override("font",font)
		option.get_popup().add_theme_font_override("font",font)
		option.focus_mode=FOCUS_NONE
		option.size_flags_horizontal=SIZE_EXPAND_FILL
	dual.text="双色"; dual.focus_mode=FOCUS_NONE
	dual.add_theme_font_override("font",font)
	options.add_child(first); options.add_child(dual); options.add_child(second)
	second.select(1); second.visible=false
	cream_layer.item_selected.connect(func(_i: int): sync_picker())
	first.item_selected.connect(func(_i: int): change_flavor())
	second.item_selected.connect(func(_i: int): change_flavor())
	dual.toggled.connect(func(on: bool):
		second.visible=on
		change_flavor())
	var recipe_row := HBoxContainer.new()
	add_child(recipe_row)
	label(recipe_row,"配方（正面→背面）")
	editor.placeholder_text="输入奶、利、奥"
	editor.add_theme_font_override("font",font); editor.clear_button_enabled=true
	editor.size_flags_horizontal=SIZE_EXPAND_FILL
	recipe_row.add_child(editor)
	var actions := HBoxContainer.new()
	add_child(actions)
	feedback.add_theme_font_override("font",font)
	feedback.size_flags_horizontal=SIZE_EXPAND_FILL
	actions.add_child(feedback)
	use_recipe.text="保存并使用"
	use_recipe.focus_mode=FOCUS_NONE
	use_recipe.add_theme_font_override("font",font)
	actions.add_child(use_recipe)
	use_recipe.pressed.connect(apply_recipe)
	editor.text_submitted.connect(func(_s: String): apply_recipe())
	editor.text_changed.connect(edit_recipe)
	visibility_changed.connect(func():
		if view_active and not is_visible_in_tree():
			exit_view()
		elif not world_mounted and is_visible_in_tree():
			animate_all=true
			queue_preview())
	item_rect_changed.connect(_frame_world_view)

## Call after setup, or pass the world parent as setup's third argument.
func mount_world(world_parent: Node3D) -> void:
	if world_mounted or not make_model.is_valid():
		return
	stage.mount_world(world_parent)
	world_mounted = true
	if is_instance_valid(_preview_container):
		_preview_container.free()
	_return_button.show()
	animate_all = false
	queue_preview()

func enter_view() -> bool:
	if not world_mounted or not stage.enter_view():
		return false
	view_active = true
	show()
	_frame_world_view.call_deferred()
	view_changed.emit(true)
	return true

func _frame_world_view() -> void:
	if not view_active:
		return
	var width := get_viewport_rect().size.x
	var left := get_global_rect().position.x
	stage.frame_beside_panel(1.0 - left / width if left > 0 and width > 0 else 0.0)

func exit_view() -> bool:
	if not view_active or not stage.exit_view():
		return false
	view_active = false
	editor.release_focus()
	view_changed.emit(false)
	return_requested.emit(return_position())
	return true

## Ground contact point. The rider controller supplies its current vertical offset.
func return_position() -> Vector3:
	return stage.return_position()

func _exit_tree() -> void:
	if world_mounted and is_instance_valid(stage):
		stage.exit_view()
		stage.queue_free()

func label(row: Control, text: String, expand := false) -> void:
	var l:=Label.new(); l.text=text; l.add_theme_font_override("font",ui_font)
	if expand: l.size_flags_horizontal=SIZE_EXPAND_FILL
	row.add_child(l)

func button(caption: String, action: Callable) -> Button:
	var b:=Button.new(); b.text=caption; b.focus_mode=FOCUS_NONE
	b.add_theme_font_override("font",ui_font); b.pressed.connect(action)
	return b

func pair_selected() -> Array:
	var a:=first.get_item_text(first.selected)
	if not dual.button_pressed: return [a]
	if second.selected==first.selected: second.select((second.selected+1)%second.item_count)
	return [a,second.get_item_text(second.selected)]

func target_index() -> int:
	return cream_layer.get_selected_id()-1

func sync_picker() -> void:
	var at:=target_index()
	if at<0 or at>=flavors.size(): return
	var pair:Array=flavors[at]; var menu:Array=Stack.FLAVORS.keys()
	updating=true
	first.select(menu.find(pair[0]))
	dual.set_pressed_no_signal(pair.size()==2)
	second.visible=dual.button_pressed
	if pair.size()==2: second.select(menu.find(pair[1]))
	updating=false

func change_flavor() -> void:
	if updating: return
	var at:=target_index()
	if at>=0 and at<flavors.size():
		flavors[at]=pair_selected()
		queue_preview()

func insert_layer(token: String) -> void:
	# The right-hand end of the recipe is laid on the table first. Add on top.
	var new_flavors:=flavors.duplicate(true)
	new_flavors.push_front(pair_selected() if token=="利" else [])
	reversed_view=false
	update_recipe(token+recipe,new_flavors,0,-1)

func undo_layer() -> void:
	if not recipe.is_empty(): update_recipe(recipe.substr(1),flavors.slice(1),-1,-1)

func set_recipe(value: String, stored: Array = []) -> void:
	animate_all=true
	update_recipe(value,Stack.clean_flavors(value,stored),-1,-1)

func edit_recipe(value: String) -> void:
	# Preserve the flavor of layers outside the edited span, including equal adjacent creams.
	var prefix:=0
	var suffix:=0
	while prefix<mini(recipe.length(),value.length()) and recipe[prefix]==value[prefix]: prefix+=1
	while suffix<mini(recipe.length(),value.length())-prefix and recipe[recipe.length()-1-suffix]==value[value.length()-1-suffix]: suffix+=1
	var next:=Stack.clean_flavors(value,[])
	for i in prefix: next[i]=flavors[i]
	for j in suffix: next[value.length()-1-j]=flavors[recipe.length()-1-j]
	for i in range(prefix,value.length()-suffix):
		if value[i]=="利": next[i]=pair_selected()
	update_recipe(value,next,prefix if value.length()>recipe.length() else -1,-1)

func update_recipe(value: String, next: Array, added: int, select_layer: int) -> void:
	recipe=value; flavors=next; added_from=added
	if editor.text!=recipe:
		editor.text=recipe; editor.caret_column=recipe.length()
	cream_layer.clear(); cream_layer.add_item("下一层口味",0)
	for i in recipe.length():
		if recipe[i]=="利": cream_layer.add_item("第 %d 层奶油" % (i+1),i+1)
	cream_layer.select(cream_layer.get_item_index(select_layer+1) if select_layer>=0 else 0)
	sync_picker()
	use_recipe.disabled=not Stack.valid(recipe)
	feedback.text=("%d 层 · 从底向上放" % recipe.length()) if Stack.valid(recipe) else ("选择材料开始叠放" if recipe.is_empty() else "配方只能包含奶、利、奥")
	queue_preview()

func queue_preview() -> void:
	build_id+=1
	call_deferred("rebuild_preview",build_id)

func rebuild_preview(id: int) -> void:
	if id!=build_id or (not world_mounted and not is_visible_in_tree()): return
	for tw in layer_tweens: tw.kill()
	layer_tweens.clear()
	for old in preview.get_children():
		preview.remove_child(old); old.queue_free()
	var depth:=0.0
	if Stack.valid(recipe):
		depth=Stack.thickness(recipe)
		preview.position.z=depth*.5
		Stack.assemble(preview,recipe,make_model,flavors)
		for node in preview.get_children():
			var index:int=node.get_index()
			if (world_mounted and not view_active) or (not animate_all and index!=added_from): continue
			var target:float=node.position.z
			var delay:=minf(1.3,(recipe.length()-1-index)*.13) if animate_all else 0.0
			node.position.z+=0.65; node.visible=false
			var tw:=create_tween(); layer_tweens.append(tw)
			tw.tween_interval(delay); tw.tween_callback(node.show)
			tw.tween_property(node,"position:z",target,.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	animate_all=false; added_from=-1
	stage.frame_stack(depth,reversed_view)

func apply_recipe() -> void:
	if Stack.valid(recipe):
		editor.release_focus()
		recipe_applied.emit(recipe,flavors.duplicate(true))
