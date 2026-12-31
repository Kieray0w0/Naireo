shader_type spatial;
uniform sampler2D glaze : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 plane;
void vertex() { plane = VERTEX.xz; }
void fragment() {
	vec2 g = plane/2.75;
	vec2 edge = 0.5-abs(fract(g)-0.5);
	float d = min(edge.x,edge.y);
	float joint = smoothstep(0.003,0.011+min(fwidth(d),0.04),d);
	float fleck = fract(sin(dot(floor(g),vec2(11.2,71.7)))*14563.8);
	vec3 tile = mix(vec3(0.76,0.64,0.46),vec3(0.58,0.69,0.56),0.28+fleck*0.36);
	if (abs(plane.y+1.0)<5.9) { tile = mix(vec3(0.82,0.74,0.57),vec3(0.73,0.66,0.53),fleck); }
	ALBEDO = mix(tile*0.70,tile,joint) * texture(glaze,plane*0.65).rgb;
	ROUGHNESS = mix(0.94,0.65,joint);
}
