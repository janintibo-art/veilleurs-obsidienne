shader_type spatial;
render_mode cull_disabled;

uniform float detail = 1.0;
uniform sampler2D reflection_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform bool baked_reflection = false;
uniform vec3 deep_tint : source_color = vec3(0.026,0.13,0.15);
uniform vec3 shallow_tint : source_color = vec3(0.11,0.36,0.36);
uniform vec3 reflection_origin = vec3(85.1,0.65,0.0);
uniform vec2 atlas_pixels = vec2(1152.0,768.0);
uniform float reflection_strength = 0.72;
varying vec3 world_pos;

// Analytic wave slope = fewer samples than finite-difference normals.
vec3 ripples(vec2 p,float t) {
	vec2 d1=vec2(1.7,1.3), d2=vec2(-2.8,1.5), d3=vec2(4.5,5.6), d4=vec2(-9.1,6.7);
	float a=dot(p,d1)+t*1.04, b=dot(p,d2)-t*0.81;
	float c=dot(p,d3)+t*1.48, d=dot(p,d4)-t*1.85;
	float h=0.039*sin(a)+0.026*sin(b)+detail*(0.012*sin(c)+0.005*sin(d));
	vec2 slope=0.039*cos(a)*d1+0.026*cos(b)*d2+detail*(0.012*cos(c)*d3+0.005*cos(d)*d4);
	return vec3(h,slope);
}
void vertex() {
	world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	VERTEX.y+=ripples(world_pos.xz,TIME).x;
	world_pos.y+=ripples(world_pos.xz,TIME).x;
}
// Box-projected static cubemap captured from the actual Godot cavern.
// It is independent of screen position and works in each XR eye.
vec3 parallax_dir(vec3 pos,vec3 r) {
	vec3 bmin=vec3(70.0,-4.5,-7.0), bmax=vec3(99.0,8.0,10.5);
	vec3 safe_r=sign(r+vec3(0.00001))*max(abs(r),vec3(0.0001));
	vec3 far_plane=mix(bmin,bmax,step(vec3(0.0),r));
	vec3 hit=(far_plane-pos)/safe_r;
	float t=max(0.0,min(hit.x,min(hit.y,hit.z)));
	return normalize(pos+r*t-reflection_origin);
}
vec2 atlas_uv(vec3 r) {
	vec3 a=abs(r);
	vec2 uv; vec2 tile;
	if(a.x>=a.y && a.x>=a.z) {
		if(r.x>0.0){tile=vec2(0,0);uv=vec2(r.z,-r.y)/a.x;}
		else {tile=vec2(1,0);uv=vec2(-r.z,-r.y)/a.x;}
	} else if(a.y>=a.z) {
		if(r.y>0.0){tile=vec2(2,0);uv=vec2(r.x,-r.z)/a.y;}
		else {tile=vec2(0,1);uv=vec2(r.x,r.z)/a.y;}
	} else {
		if(r.z>0.0){tile=vec2(1,1);uv=vec2(-r.x,-r.y)/a.z;}
		else {tile=vec2(2,1);uv=vec2(r.x,-r.y)/a.z;}
	}
	vec2 cell=atlas_pixels/vec2(3.0,2.0);
	// Avoid neighboring face bleed, including when a low mip is read.
	uv=mix(vec2(5.0),cell-vec2(5.0),uv*0.5+0.5);
	return (tile*cell+uv)/atlas_pixels;
}
void fragment() {
	vec2 p=world_pos.xz;
	vec3 w=ripples(p,TIME);
	vec3 n=normalize(vec3(-w.y,1.0,-w.z));
	vec3 nv=normalize((VIEW_MATRIX*vec4(n,0.0)).xyz);
	NORMAL=nv;
	float ndv=clamp(dot(nv,VIEW),0.0,1.0);
	float fresnel=0.045+0.955*pow(1.0-ndv,4.0);
	vec3 view_w=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.0)).xyz);
	vec3 reflection_normal=normalize(vec3(-w.y*0.68,1.0,-w.z*0.68));
	vec3 ray=reflect(-view_w,reflection_normal);
	// Baked room radiance + exact light-dependent specular from the PBR shader.
	vec3 env=mix(vec3(0.025,0.065,0.085),vec3(0.12,0.30,0.30),clamp(ray.y,0.0,1.0));
	if(baked_reflection) {
		vec3 corrected=parallax_dir(world_pos,ray);
		env=textureLod(reflection_atlas,atlas_uv(corrected),mix(2.8,1.4,detail)).rgb;
	}
	float edge=1.0-smoothstep(0.02,0.67,min(p.x-81.0,89.2-p.x)+w.x*0.6);
	float lace=0.5+0.5*sin(p.y*15.0+sin(p.x*7.0+TIME)*2.1-TIME*1.2);
	float foam=edge*smoothstep(0.60,0.95,lace)*(0.16+0.14*detail);
	vec3 base=mix(deep_tint,shallow_tint,edge*0.46+0.10);
	ALBEDO=mix(base,vec3(0.35,0.64,0.60),foam*0.55);
	ROUGHNESS=mix(0.25,0.115,detail)+foam*0.28;
	METALLIC=0.16;
	SPECULAR=0.82;
	EMISSION=env*(0.14+fresnel*reflection_strength)+shallow_tint*foam*0.09;
}
