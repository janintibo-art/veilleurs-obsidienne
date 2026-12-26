shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

uniform float phase = 0.0;
uniform float detail = 1.0;

float hash(vec2 p) {
    return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);
}
float noise2(vec2 p) {
    vec2 i=floor(p), f=fract(p);
    vec2 s=f*f*(3.0-2.0*f);
    return mix(mix(hash(i),hash(i+vec2(1.0,0.0)),s.x),
        mix(hash(i+vec2(0.0,1.0)),hash(i+vec2(1.0,1.0)),s.x),s.y);
}
void fragment() {
    float h=1.0-UV.y;
    float t=TIME*2.35+phase;
    float curl=(noise2(vec2(h*3.2,t*0.68))-0.5)*0.43*h;
    float x=(UV.x-0.5)*2.0-curl;
    float turbulence=noise2(vec2(UV.x*3.4,h*4.9-t));
    float thin=0.77*pow(max(0.0,1.0-h),0.66);
    float scallop=mix(0.74,1.19,turbulence);
    float shape=1.0-smoothstep(thin*scallop*0.62,thin*scallop+0.07,abs(x));
    float top=1.0-smoothstep(0.80,0.99,h+0.12*(turbulence-0.5));
    float base=smoothstep(0.0,0.10,h);
    float flicker=0.84+0.16*noise2(vec2(t*3.7,phase));
    float strands=mix(1.0,0.58+0.42*noise2(vec2(x*7.0,h*10.0-t*1.6)),detail);
    float hot=clamp(1.0-h-abs(x)*0.62+0.1*turbulence,0.0,1.0);
    vec3 red=vec3(0.94,0.23,0.027);
    vec3 amber=vec3(1.0,0.62,0.085);
    vec3 white_hot=vec3(1.0,0.94,0.59);
    ALBEDO=mix(mix(red,amber,smoothstep(0.05,0.53,hot)),white_hot,smoothstep(0.49,0.88,hot));
    ALPHA=clamp(shape*top*base*flicker*strands*0.89,0.0,0.92);
}
