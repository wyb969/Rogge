shader_type canvas_item;
render_mode unshaded;
uniform vec4 shaft_color : source_color;
uniform vec2 sun_direction = vec2(0.65, 0.76);
uniform float strength = 0.0;
uniform float clock = 0.0;
varying vec3 phases;
void vertex() {
	// All three phases are affine in world position. Interpolating them keeps
	// the rays fixed in the world without recomputing their axes per fragment.
	vec2 world_at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	vec2 across = vec2(-sun_direction.y, sun_direction.x);
	float x = dot(world_at, across);
	phases = vec3(x * 0.039 + sin(clock * 0.13) * 0.16, x * 0.071 + 1.9,
			dot(world_at, sun_direction) * 0.008 + clock * 0.11);
}
void fragment() {
	// Integer powers x^12 and y^22 keep the two authored beam profiles.
	vec3 waves = sin(phases);
	vec2 positive = max(waves.xy, vec2(0.0));
	vec2 squared = positive * positive;
	vec2 fourth = squared * squared;
	vec2 eighth = fourth * fourth;
	float broad = eighth.x * fourth.x;
	float fine = eighth.y * eighth.y * fourth.y * squared.y;
	float breakup = 0.72 + 0.28 * waves.z;
	COLOR = vec4(shaft_color.rgb, min(0.18, (broad * 0.16 + fine * 0.055) * breakup) * strength);
}
