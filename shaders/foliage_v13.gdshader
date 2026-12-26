shader_type spatial;
render_mode cull_disabled;
uniform float wind_strength=0.055;
uniform vec3 leaf_dark : source_color=vec3(0.13,0.26,0.12);
uniform vec3 leaf_light : source_color=vec3(0.40,0.53,0.20);
varying float seed;
void vertex(){
	seed=INSTANCE_CUSTOM.x;
	float t=UV.y;
	float phase=TIME*1.65+seed*19.0;
	VERTEX.z+=wind_strength*t*t*sin(phase);
	VERTEX.x+=0.35*wind_strength*t*t*cos(phase*0.72);
}
void fragment(){
	float vein=1.0-smoothstep(0.018,0.065,abs(UV.x-0.5));
	float side=0.5+0.5*cos((UV.y*5.7+abs(UV.x-0.5)*3.3)*6.28318);
	float detail=0.78+0.14*side+0.08*sin(UV.y*55.0+UV.x*22.0);
	vec3 leaf=mix(leaf_dark,leaf_light,0.20+0.57*seed+0.18*UV.y);
	ALBEDO=leaf*detail+vein*leaf_light*0.22;
	ROUGHNESS=0.73;
	SPECULAR=0.33;
	// Small green subsurface-like contribution without expensive transmission.
	EMISSION=leaf*0.035;
}
