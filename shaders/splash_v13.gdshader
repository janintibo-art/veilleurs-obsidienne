shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
uniform vec4 tint : source_color=vec4(0.58,0.88,0.88,1.0);
void fragment(){
	vec2 q=(UV-vec2(0.5))*2.0;
	float r=length(q);
	float edge=1.0-smoothstep(0.52,1.0,r);
	float wobble=sin(atan(q.y,q.x)*9.0+TIME*2.0)*0.047;
	float ripple=pow(0.5+0.5*cos((r+wobble)*26.0-TIME*4.3),7.0);
	float foam=(1.0-smoothstep(0.05,0.45,r))*(0.55+0.45*sin(q.x*24.0+q.y*19.0+TIME*5.1));
	ALBEDO=tint.rgb;
	ALPHA=edge*(0.13*ripple+0.48*foam);
}
