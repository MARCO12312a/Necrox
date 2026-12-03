shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.6;
uniform float vignette_radius : hint_range(0.0, 1.5) = 0.55;
uniform float vignette_softness : hint_range(0.01, 1.5) = 0.6;
uniform vec4 vignette_color : source_color = vec4(0.03, 0.0, 0.01, 1.0);
uniform vec4 tint : source_color = vec4(1.0, 0.97, 0.94, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.03, 0.0, 0.012, 1.0);
uniform float contrast : hint_range(0.5, 2.0) = 1.06;
uniform float contrast_pivot : hint_range(0.0, 1.0) = 0.3;
uniform float saturation : hint_range(0.0, 2.0) = 0.92;
uniform vec4 damage_color : source_color = vec4(0.9, 0.02, 0.04, 1.0);
uniform float damage : hint_range(0.0, 1.0) = 0.0;
uniform float low_health : hint_range(0.0, 1.0) = 0.0;
uniform float aberration : hint_range(0.0, 1.0) = 0.0;
uniform float aberration_pixels = 12.0;
uniform sampler2D blood_tex : filter_nearest;
uniform float blood : hint_range(0.0, 1.0) = 0.0;
uniform float blood_time = 0.0;
uniform float blood_saturation = 0.35;
uniform vec4 drip_color : source_color = vec4(0.42, 0.0, 0.03, 1.0);
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.96, 0.9, 1.0);

float hash1(float n) {
	return fract(sin(n * 91.3458) * 47453.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float dist = length(c) * 1.4142;
	vec2 off = normalize(c + vec2(0.00001)) * aberration * aberration_pixels * SCREEN_PIXEL_SIZE * dist;
	vec3 col;
	col.r = texture(screen_tex, uv + off).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - off).b;
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(lum), col, saturation + blood_saturation * blood);
	col = (col - contrast_pivot) * contrast + contrast_pivot;
	col *= tint.rgb;
	col += shadow_tint.rgb * (1.0 - clamp(lum, 0.0, 1.0));
	float v = smoothstep(vignette_radius, vignette_radius + vignette_softness, dist);
	col = mix(col, vignette_color.rgb, v * vignette_strength);
	float edge = smoothstep(0.3, 1.0, dist);
	float hurt = clamp(damage + low_health, 0.0, 1.0);
	col = mix(col, damage_color.rgb, edge * hurt * 0.85);
	if (blood > 0.0) {
		col = mix(col, damage_color.rgb, edge * blood * (0.25 + 0.2 * sin(TIME * 7.0)));
		vec4 b = texture(blood_tex, uv);
		if (b.a > 1.0 - blood * 0.6) {
			col = mix(col, b.rgb * (0.7 + 0.3 * blood), 0.92);
		}
		float column = floor(uv.x * 192.0);
		float pick = hash1(column);
		if (pick < 0.22) {
			float grow = clamp(blood_time * (0.08 + 0.12 * hash1(column + 7.0)), 0.0, 1.0);
			float len = (0.08 + 0.32 * hash1(column + 3.0)) * grow * blood;
			float cell_y = floor(uv.y * 108.0) / 108.0;
			if (cell_y < len) {
				col = mix(col, drip_color.rgb, 0.9);
			}
		}
	}
	col = mix(col, flash_color.rgb, flash);
	COLOR = vec4(max(col, vec3(0.0)), 1.0);
}
