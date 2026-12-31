extends RefCounted

static var textures := {}

static func texture(name: String, relief := false) -> Texture2D:
	var file := name + ("_nr" if relief else "")
	if not textures.has(file):
		var path := ProjectSettings.globalize_path("res://finishes/%s.png" % file)
		var image := Image.load_from_file(path)
		image.generate_mipmaps()
		textures[file] = ImageTexture.create_from_image(image)
	return textures[file]

static func apply(mat: StandardMaterial3D, finish: String, repeat: float, relief: float, roughness: float) -> void:
	mat.albedo_texture = texture(finish)
	mat.normal_enabled = true
	mat.normal_texture = texture(finish,true)
	mat.normal_scale = relief
	mat.roughness_texture = mat.normal_texture
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
	mat.roughness = roughness
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE*repeat
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

static func dress_furniture(mat: StandardMaterial3D) -> void:
	match mat.resource_name:
		"Waxed walnut":
			mat.albedo_color = Color("976447")
			apply(mat,"walnut",0.62,0.87,0.91)
		"Turned walnut","Golden inlay","Lacquered rim","French polished ebonised wood":
			apply(mat,"walnut",0.85,0.47,0.72)
		"Oatmeal linen","Burgundy felt":
			apply(mat,"weave",1.45,1.15,1.0)
		"Woven wine red":
			apply(mat,"weave",2.8,0.72,1.0)
		"Oxblood leather":
			apply(mat,"leather",1.30,1.05,0.98)
		"Sheet music":
			apply(mat,"nap",2.0,0.65,1.0)
		"Mandarin rind":
			apply(mat,"leather",1.6,1.25,1.0)
		"Carmine apple","Green pear","Celadon glaze","Underglaze band":
			apply(mat,"ceramic",1.4,0.53,0.73)
