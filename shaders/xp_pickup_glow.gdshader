shader_type canvas_item;
render_mode unshaded, blend_add;
uniform vec2 bar_size = vec2(200.0,30.0);
uniform float fill_ratio = 0.0;
uniform float energy = 0.0;
uniform float tone = 0.0;
uniform float heat = 0.0;
uniform float kick = 0.0;

void fragment() {
	// Display pixels, including a 22 px band above the track for the combo.
	vec2 p = UV*(bar_size+vec2(20.0,32.0))-vec2(10.0,22.0);
	float edge = 2.0;
	float width = clamp(bar_size.x*fill_ratio-edge,0.0,bar_size.x-2.0*edge);
	vec2 half_fill = vec2(width*0.5,bar_size.y*0.5-edge);
	vec2 q = abs(p-vec2(edge+half_fill.x,bar_size.y*0.5))-half_fill;
	float d = max(q.x,q.y);
	float above = edge-p.y;
	float hot = smoothstep(0.14,0.23,heat);
	float light = (1.0-smoothstep(0.0,2.0,abs(d)))*(0.24+kick*0.16);
	light += 0.12*max(0.0,1.0-abs(d)*0.22);
	vec3 tint = mix(vec3(0.38,0.8,1.0),vec3(1.0,0.73,0.23),tone);
	vec3 glow = tint*light*energy;

	// Fire never crosses the percentage or the empty part of the track.
	if (above > 0.0 && q.x < 0.0 && hot > 0.0) {
		float x = floor(p.x*0.5)*2.0;
		float y = floor(above);
		float t = TIME*1.25;
		float shape = 0.56+0.22*sin(x*0.22-t*8.0)+0.17*sin(x*0.53+t*6.0)+0.1*sin(x*0.91-t*13.0);
		float height = (5.0+heat*11.0)*(0.8+0.2*kick)*max(0.12,shape);
		float v = y/height;
		float body = (1.0-smoothstep(0.65,1.0,v))*smoothstep(0.0,2.0,-q.x);
		vec3 fire = mix(vec3(1.0,0.20,0.025),vec3(1.0,0.84,0.24),1.0-smoothstep(0.0,0.78,v));
		float sparks = 0.0;
		for (int i=0; i<4; i++) {
			float f = float(i);
			float life = fract(TIME*1.8+f*0.27);
			vec2 at = vec2(edge+fract(f*0.381+0.17)*width+sin(life*5.0+f)*2.0,life*(9.0+heat*12.0));
			vec2 gap = abs(vec2(p.x,above)-at);
			sparks += (1.0-smoothstep(0.7,1.5,max(gap.x,gap.y)))*(1.0-life*0.6)*heat;
		}
		glow += hot*sqrt(energy)*(fire*body*(0.5+0.35*heat)+vec3(1.0,0.79,0.32)*sparks);
	}
	COLOR = vec4(glow,min(width,1.0));
}
