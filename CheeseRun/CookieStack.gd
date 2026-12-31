extends RefCounted

const PARTS := {"奶":"DragonWafer","利":"VanillaLayer","奥":"OreoWafer"}
const DEPTH := {"奶":0.229,"利":0.190,"奥":0.231}
const PRESETS := ["奶利奥","奥利奥","奥利利利利奥"]
const FLAVORS := {"原味": Color("#fffcf8"), "草莓": Color("#e997a2"),
	"薄荷": Color("#b0cfaa"), "巧克力": Color("#85533e"), "柠檬": Color("#f4df99")}
const RIBBON := {"原味": Color("#f6f1ec"), "草莓": Color("#b95d70"),
	"薄荷": Color("#85ac85"), "巧克力": Color("#593526"), "柠檬": Color("#e7be64")}

static func clean_pair(raw: Variant) -> Array:
	if typeof(raw) != TYPE_ARRAY or raw.is_empty() or not FLAVORS.has(raw[0]):
		return ["原味"]
	if raw.size()>1 and FLAVORS.has(raw[1]) and raw[1]!=raw[0]:
		return [raw[0],raw[1]]
	return [raw[0]]

static func clean_flavors(recipe: String, raw: Variant) -> Array:
	var out := []
	for i in recipe.length():
		var pair: Variant = raw[i] if raw is Array and i<raw.size() else null
		out.append(clean_pair(pair) if recipe[i]=="利" else [])
	return out

static func flavor_layer(node: Node3D, pair: Array) -> void:
	for mesh: MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
		for i in mesh.mesh.get_surface_count():
			var mat := mesh.get_active_material(i) as ShaderMaterial
			if not mat or mat.shader!=preload("res://vanilla_layers.gdshader"): continue
			var flavored := mat.duplicate() as ShaderMaterial
			flavored.set_shader_parameter("first_color", FLAVORS[pair[0]])
			flavored.set_shader_parameter("second_color", FLAVORS[pair.back()])
			flavored.set_shader_parameter("first_ribbon", RIBBON[pair[0]])
			flavored.set_shader_parameter("second_ribbon", RIBBON[pair.back()])
			flavored.set_shader_parameter("split",pair.size()==2)
			mesh.set_surface_override_material(i,flavored)

static func valid(recipe: String) -> bool:
	if recipe.is_empty(): return false
	for layer in recipe:
		if not PARTS.has(layer): return false
	return true

static func thickness(recipe: String) -> float:
	var total := 0.0
	for layer in recipe: total += float(DEPTH[layer])
	return total

static func assemble(parent: Node3D, recipe: String, make_model: Callable, flavors: Array = []) -> void:
	# Text reads front (+Z) to back (-Z). Adjacent layers share a contact plane.
	var edge := thickness(recipe)*0.5
	for i in recipe.length():
		var token := recipe.substr(i,1)
		var depth := float(DEPTH[token])
		var center := edge-depth*.5
		var node: Node3D = make_model.call(parent,PARTS[token],Vector3(0,0,center))
		if token=="利":
			flavor_layer(node, clean_pair(flavors[i] if i<flavors.size() else null))
		node.name = "Layer%d" % (i+1)
		if center < -0.00001 and token != "利": node.rotation.y = PI
		edge -= depth
