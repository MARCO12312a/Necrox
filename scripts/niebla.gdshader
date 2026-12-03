shader_type canvas_item;

uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform vec4 fog_color : source_color = vec4(0.62, 0.48, 0.5, 1.0);
uniform float density : hint_range(0.0, 1.0) = 0.22;
uniform float noise_scale = 1400.0;
uniform vec2 drift = vec2(18.0, 6.0);
uniform vec2 drift_2 = vec2(-11.0, 4.0);
uniform float pixel_size = 10.0;
uniform float steps = 6.0;
uniform float low = 0.35;
uniform float high = 0.85;

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = floor(world / pixel_size) * pixel_size;
	float n1 = texture(noise_tex, (p + drift * TIME) / noise_scale).r;
	float n2 = texture(noise_tex, (p + drift_2 * TIME) / (noise_scale * 0.6) + vec2(0.37, 0.71)).r;
	float n = smoothstep(low, high, n1 * 0.6 + n2 * 0.4);
	n = floor(n * steps) / steps;
	COLOR = vec4(fog_color.rgb, n * density);
}
