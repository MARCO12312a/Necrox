shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float scanline_count = 270.0;
uniform float scanline_strength : hint_range(0.0, 1.0) = 0.3;
uniform float noise_strength : hint_range(0.0, 1.0) = 0.06;
uniform float noise_pixel_size = 4.0;
uniform float static_amount : hint_range(0.0, 1.0) = 0.0;
uniform float aberration_pixels = 2.0;
uniform float roll_speed = 0.06;
uniform float roll_strength : hint_range(0.0, 1.0) = 0.05;
uniform float flicker_strength : hint_range(0.0, 0.5) = 0.05;
uniform float tear_amount = 0.0;
uniform float vignette_strength : hint_range(0.0, 3.0) = 1.1;
uniform float curvature : hint_range(0.0, 0.5) = 0.08;
uniform vec4 tint : source_color = vec4(0.85, 1.0, 0.9, 1.0);

float rand(vec2 co) {
	return fract(sin(dot(co, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 centered = SCREEN_UV - 0.5;
	vec2 uv = SCREEN_UV + centered * dot(centered, centered) * curvature;
	float frame = floor(TIME * 24.0);
	float row = floor(uv.y * scanline_count);
	float tear_row = step(0.9, rand(vec2(frame, floor(row / 6.0))));
	uv.x += (rand(vec2(row, frame)) - 0.5) * tear_amount * tear_row;
	float shift = aberration_pixels * SCREEN_PIXEL_SIZE.x * (1.0 + static_amount * 4.0);
	vec3 color;
	color.r = texture(screen_tex, uv + vec2(shift, 0.0)).r;
	color.g = texture(screen_tex, uv).g;
	color.b = texture(screen_tex, uv - vec2(shift, 0.0)).b;
	float scan = 0.5 + 0.5 * sin(uv.y * scanline_count * 6.28318);
	color *= 1.0 - scanline_strength * scan;
	float roll = fract(uv.y + TIME * roll_speed);
	color += roll_strength * smoothstep(0.0, 0.04, roll) * smoothstep(0.12, 0.04, roll);
	vec2 cell = floor(FRAGCOORD.xy / noise_pixel_size);
	float noise = rand(cell + frame * 1.37);
	color = mix(color, vec3(noise), clamp(noise_strength + static_amount, 0.0, 1.0));
	color *= 1.0 - flicker_strength * rand(vec2(frame, 7.0));
	color *= tint.rgb;
	color *= clamp(1.0 - dot(centered, centered) * vignette_strength, 0.0, 1.0);
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		color = vec3(0.0);
	}
	COLOR = vec4(color, 1.0);
}
