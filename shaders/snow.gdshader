shader_type canvas_item;
// Snowy ground tinted with the background color. Bumps are lit by the sun; tiny
// sparkles glint while the sun is up. `scroll` moves the snow down as the ball rolls on.

uniform vec3 base_color : source_color = vec3(1.0);
uniform vec2 size = vec2(1080.0, 1920.0);
uniform float scroll = 0.0; // pixels, wrapped by the game to a multiple of TILE
uniform vec2 sun_dir = vec2(1.0, -0.3); // screen direction towards the sun
uniform float sun_height = 0.5; // 0 = horizon, 1 = overhead
uniform float sunlight = 1.0; // 0 at night
uniform float time = 0.0;
uniform sampler2D bumps : hint_normal, repeat_enable, filter_linear_mipmap;

const float TILE = 720.0; // world pixels per noise tile (game wraps scroll by this)

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 world = UV * size - vec2(0.0, scroll);
	vec3 n1 = texture(bumps, world / TILE).rgb * 2.0 - 1.0;
	vec3 n2 = texture(bumps, world / (TILE / 4.0) + 0.37).rgb * 2.0 - 1.0;
	vec3 n = normalize(vec3((n1.xy * 0.7 + n2.xy * 0.45) * vec2(1.0, -1.0), 1.0));

	vec3 light = normalize(vec3(normalize(sun_dir) * (1.0 - sun_height * 0.8), 0.25 + sun_height));
	float diffuse = clamp(dot(n, light), 0.0, 1.0);
	float flat_diffuse = light.z; // what a perfectly flat patch would get
	float relief = mix(0.0, diffuse - flat_diffuse, sunlight) + (n.z - 1.0) * 0.6 * (1.0 - sunlight);

	vec3 shadow_tint = base_color * vec3(0.8, 0.85, 0.96);
	vec3 bright_tint = mix(base_color, vec3(1.0), 0.4);
	vec3 col = base_color;
	col = mix(col, shadow_tint, clamp(-relief * 3.0, 0.0, 1.0));
	col = mix(col, bright_tint, clamp(relief * 2.5, 0.0, 1.0));

	// Sparkles: a few cells glint, each with its own rhythm.
	vec2 cell = floor(world / 9.0);
	float h = hash(cell);
	if (h > 0.985) {
		vec2 f = fract(world / 9.0) - 0.5;
		float d = length(f);
		float tw = pow(max(sin(time * 2.2 + h * 80.0), 0.0), 6.0);
		col += vec3(1.0, 0.98, 0.9) * smoothstep(0.35, 0.0, d) * tw * (0.25 + 0.75 * sunlight) * 0.6;
	}
	COLOR = vec4(col, 1.0);
}
