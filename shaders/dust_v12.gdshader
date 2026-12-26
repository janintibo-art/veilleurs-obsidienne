shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, shadows_disabled;
uniform vec4 tint : source_color = vec4(0.9,0.7,0.43,1.0);
varying float strength;
void vertex() {
	float seed=INSTANCE_CUSTOM.x*37.0;
	VERTEX.x+=sin(TIME*0.23+seed)*0.34;
	VERTEX.y+=sin(TIME*0.18+seed*3.0)*0.28;
	VERTEX.z+=cos(TIME*0.17+seed*1.73)*0.26;
	strength=0.4+0.6*sin(TIME*0.41+seed)*sin(TIME*0.41+seed);
}
void fragment() {
	float glow=exp(-dot(UV-vec2(0.5),UV-vec2(0.5))*18.0);
	ALBEDO=tint.rgb;
	ALPHA=glow*strength*0.53*(1.0-smoothstep(13.0,28.0,length(VERTEX)));
}
