shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
uniform float detail=1.0;
uniform float flow_speed=1.0;
uniform vec4 water_color : source_color=vec4(0.15,0.48,0.53,1.0);
uniform vec4 foam_color : source_color=vec4(0.74,0.94,0.92,1.0);
varying vec3 world_pos;
float hash12(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float n2(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash12(i),hash12(i+vec2(1,0)),f.x),mix(hash12(i+vec2(0,1)),hash12(i+1.0),f.x),f.y);}
void vertex(){
	world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	float t=TIME*flow_speed;
	float width=sin(UV.y*3.14159);
	VERTEX.z+=0.045*width*sin(UV.y*28.0-t*7.0+UV.x*14.0);
	VERTEX.x+=0.017*width*sin(UV.y*36.0-t*9.0+UV.x*9.0);
}
void fragment(){
	float t=TIME*flow_speed;
	float edge=smoothstep(0.0,0.11,UV.x)*(1.0-smoothstep(0.89,1.0,UV.x));
	float stream=n2(vec2(UV.x*25.0+sin(UV.y*13.0-t*3.0)*0.45,UV.y*7.0-t*3.0));
	float threads=0.5+0.5*sin(UV.x*121.0+sin(UV.y*29.0-t*8.0)*1.5);
	float drops=n2(vec2(UV.x*44.0,UV.y*19.5-t*8.0));
	float turbulence=stream*0.65+threads*0.23+detail*drops*0.12;
	float bottom=smoothstep(0.68,1.0,UV.y);
	float foam=smoothstep(0.47,0.82,turbulence+bottom*0.25);
	ALBEDO=mix(water_color.rgb,foam_color.rgb,foam*0.71);
	ROUGHNESS=0.32;
	SPECULAR=0.6;
	EMISSION=mix(water_color.rgb*0.12,foam_color.rgb*0.34,foam);
	ALPHA=edge*(0.39+0.48*foam)*(0.82+0.18*bottom);
}
