shader_type spatial;
uniform sampler2D heights : repeat_disable, filter_linear;
uniform sampler2D leather : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 grid;
uniform float cell;
varying vec2 surface_pos;
varying float pressure;
varying vec2 slope;

void vertex() {
	surface_pos = VERTEX.xz;
	vec2 uv = (VERTEX.xz/cell + 0.5*grid)/grid;
	vec2 texel = 1.0/grid;
	float h = textureLod(heights,uv,0.0).r;
	float dx = textureLod(heights,uv+vec2(texel.x,0),0.0).r-textureLod(heights,uv-vec2(texel.x,0),0.0).r;
	float dz = textureLod(heights,uv+vec2(0,texel.y),0.0).r-textureLod(heights,uv-vec2(0,texel.y),0.0).r;
	VERTEX.y += h*cell;
	NORMAL = normalize(vec3(-dx,2.0,-dz));
	slope = vec2(dx,dz)*0.5;
	pressure = clamp(-h*cell,0.0,1.0);
}

void fragment() {
	vec2 stretched = surface_pos+slope*pressure*0.45;
	vec2 uv = stretched*0.14;
	vec4 pores = texture(grain,uv);
	vec2 diamonds = vec2(stretched.x+stretched.y,stretched.x-stretched.y)/4.5;
	vec2 lines = abs(fract(diamonds+0.5)-0.5);
	float seam = 1.0-smoothstep(.002,.009+max(fwidth(diamonds.x),fwidth(diamonds.y)),min(lines.x,lines.y));
	ALBEDO = vec3(.205,.061,.043)*texture(leather,uv).rgb*(1.0-0.18*pressure)*(1.0-.26*seam);
	ROUGHNESS = clamp(pores.a-0.09*pressure,0.35,1.0);
	NORMAL_MAP = pores.rgb;
	NORMAL_MAP_DEPTH = 0.43;
}
