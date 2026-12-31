shader_type spatial;

uniform vec4 baked_color : source_color;
uniform bool embossed = false;
varying vec3 crumb_position;

void vertex() {
	crumb_position = VERTEX;
}

float grain(vec3 p) {
	p = fract(p * 0.3183 + vec3(0.13, 0.37, 0.61));
	p *= 17.0;
	return fract(p.x*p.y*p.z*(p.x+p.y+p.z));
}

float crumb(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = smoothstep(vec3(0.0), vec3(1.0), fract(p));
	vec4 a = vec4(grain(cell),grain(cell+vec3(1,0,0)),grain(cell+vec3(0,1,0)),grain(cell+vec3(1,1,0)));
	vec4 b = vec4(grain(cell+vec3(0,0,1)),grain(cell+vec3(1,0,1)),grain(cell+vec3(0,1,1)),grain(cell+vec3(1,1,1)));
	vec4 s = mix(a,b,f.z);
	return mix(mix(s.x,s.y,f.x),mix(s.z,s.w,f.x),f.y);
}

void fragment() {
	float pores = crumb(crumb_position*74.0);
	float toasted = crumb(crumb_position*18.0);
	float detail = 1.0-smoothstep(0.008,0.026,length(fwidth(crumb_position)));
	float relief = (pores-0.5)*detail;
	ALBEDO = baked_color.rgb * (0.70+0.55*toasted+0.83*relief);
	SPECULAR = 0.5;
	if (embossed) {
		// Keep the stamp and the surrounding florets in the same roast.
		ALBEDO = baked_color.rgb*(0.76+0.32*toasted+0.32*relief);
		SPECULAR = 0.24;
	}
	ROUGHNESS = 0.88-0.12*pores;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 sx = cross(dy,NORMAL);
	vec3 sy = cross(NORMAL,dx);
	float det = dot(dx,sx);
	NORMAL = normalize(abs(det)*NORMAL - sign(det)*(embossed ? 0.00055 : 0.0015)*(dFdx(relief)*sx+dFdy(relief)*sy));
}
