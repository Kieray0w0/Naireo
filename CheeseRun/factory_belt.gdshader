shader_type spatial;
uniform float travel;
varying vec3 p;
void vertex() { p = VERTEX; }
void fragment() {
	float seam = abs(fract((p.x-travel)*0.5)-0.5);
	float rib = 1.0-smoothstep(0.012,0.041+min(fwidth(seam),0.06),seam);
	float stripe = 1.0-smoothstep(0.025,0.07,abs(abs(p.z)-3.37));
	ALBEDO = mix(mix(vec3(0.049,0.099,0.092),vec3(0.105,0.171,0.151),rib),vec3(0.77,0.56,0.24),stripe);
	ROUGHNESS = 0.77;
}
