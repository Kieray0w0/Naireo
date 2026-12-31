shader_type spatial;
uniform vec4 first_color : source_color = vec4(1.0,1.0,1.0,1.0);
uniform vec4 second_color : source_color = vec4(1.0,1.0,1.0,1.0);
uniform vec4 first_ribbon : source_color = vec4(.97,.95,.93,1.0);
uniform vec4 second_ribbon : source_color = vec4(.97,.95,.93,1.0);
uniform bool split = false;
varying vec3 local_pos;
void vertex() {
	local_pos = VERTEX;
}
void fragment() {
	float a = atan(local_pos.y,local_pos.x);
	float h = (local_pos.z+0.095)/0.19;
	float warp = 0.004*sin(4.0*a+0.8*h)+0.0025*cos(7.0*a-h);
	float ring = (local_pos.z-warp+0.095)/0.19;
	float seam = abs(fract(ring+0.5)-0.5);
	float crease = (1.0-smoothstep(0.018,0.16,seam))*smoothstep(.68,.73,length(local_pos.xy));
	float fold = sin(15.0*a + 0.88*sin(3.0*a) + ring*1.4);
	float variation = .009*fold;
	float boundary = local_pos.x+.24*local_pos.y+.034*sin(6.0*local_pos.y+ring*.45);
	float half_mix = split ? smoothstep(-.017,.017,boundary) : 0.0;
	vec3 creme = mix(first_color.rgb,second_color.rgb,half_mix);
	vec3 concentrate = mix(first_ribbon.rgb,second_ribbon.rgb,half_mix);
	float ribbon = 1.0-smoothstep(.03,.17,abs(ring-.47-.18*sin(4.0*a)-.06*sin(11.0*a)));
	ALBEDO = mix(creme,concentrate,.28*ribbon)*(.97-.16*crease+variation);
	ROUGHNESS = mix(.61+.035*fold,.78,crease);
	SPECULAR = .26;
}
