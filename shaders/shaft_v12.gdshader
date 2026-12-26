shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0,0.72,0.36,1.0);
uniform float opacity = 0.09;
void fragment() {
	float edge=pow(max(0.0,1.0-abs(UV.x*2.0-1.0)),2.3);
	float ends=smoothstep(0.0,0.10,UV.y)*(1.0-smoothstep(0.54,1.0,UV.y));
	float haze=0.80+0.20*sin(UV.y*26.0+sin(UV.x*6.0+TIME*0.18)*1.6);
	ALBEDO=tint.rgb;
	ALPHA=edge*ends*haze*opacity;
}
