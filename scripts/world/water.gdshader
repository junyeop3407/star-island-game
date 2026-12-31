shader_type canvas_item;
render_mode unshaded;

uniform float clock = 0.0;
uniform float pixel_width = 1280.0;
uniform float pixel_height = 120.0;
uniform float lighthouse_x = 0.1;
uniform int island_count = 0;
uniform float island_x[3];
uniform float island_width[3];
uniform float island_lit[3];
uniform float island_scale[3];
uniform bool spica = false;  // Spica lamp: only the lighthouse reflection turns blue-white.
uniform vec3 spica_color = vec3(1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1,311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
		mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}

float reflection(float x, float depth, float source_x, float intensity, float wave, float scale) {
	float spread = (3.5+depth*21.0)*scale;
	float displacement = sin(depth*43.0+clock*1.4)*spread*0.35;
	float dist = (x-source_x+displacement)/spread;
	float core = exp(-dist*dist*1.9);
	float broken = smoothstep(0.36,0.84,wave) * (0.32+0.68*pow(0.5+0.5*sin(depth*95.0+clock*1.6),2.0));
	return core * intensity * (0.16+broken*2.2) * (1.0-depth*0.30);
}

void fragment() {
	vec2 xy = floor(UV*vec2(pixel_width,pixel_height));
	float d = UV.y;
	float perspective = 1.0 + d*4.0;
	float wave = noise(vec2(xy.x/(7.0*perspective) + clock*0.17, xy.y*0.46-clock*0.35));
	float wave2 = noise(vec2(xy.x/(3.4*perspective)-clock*0.19,xy.y*0.76+clock*0.28));
	float band = sin(xy.y*(1.5-d*0.45) + wave*4.0 + clock*0.65);
	float ripple = smoothstep(0.27,0.84,wave) * smoothstep(0.22,0.88,band);
	vec3 col = mix(vec3(0.105,0.20,0.29), vec3(0.025,0.072,0.15),d);
	col += vec3(0.019,0.042,0.064)*wave2;
	col += vec3(0.07,0.12,0.17)*ripple;
	col += vec3(0.13,0.20,0.22)*pow(ripple,6.0);
	col *= 1.0+0.10*sin(xy.x*0.015+d*9.0);
	float lamp = reflection(xy.x,d,lighthouse_x,0.87,wave*0.65+wave2*0.35,1.0);
	float gold = lamp;
	for (int i = 0; i < island_count && i < 3; i++) {
		if (island_lit[i] <= 0.0) {
			continue;
		}
		float x = island_x[i];
		float width = island_width[i];
		float scale = island_scale[i];
		float village = reflection(xy.x,d,x,0.95,wave,scale);
		village += reflection(xy.x,d,x-width*0.27,0.64,wave2,scale);
		village += reflection(xy.x,d,x-width*0.14,0.40,wave,scale);
		village += reflection(xy.x,d,x+width*0.17,0.70,wave2,scale);
		village += reflection(xy.x,d,x+width*0.34,0.55,wave,scale);
		// Small islands reflect less light, proportional to their scale.
		gold += island_lit[i]*village*scale;
	}
	// Total brightness stays; only the lighthouse share changes colour (share 0 when off).
	float share = spica ? lamp/max(gold,0.000001) : 0.0;
	col += mix(vec3(0.95,0.52,0.14),spica_color*0.72,share)*gold*0.74;
	col += mix(vec3(1.0,0.81,0.45),spica_color,share)*pow(clamp(gold,0.0,1.0),3.0)*0.70;
	float horizon = exp(-d*46.0);
	col += vec3(0.035,0.075,0.10)*horizon;
	COLOR = vec4(clamp(col,0.0,1.0),1.0);
}
