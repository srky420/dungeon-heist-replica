shader_type canvas_item;
// Shockwave ripple, chromatic split, hurt vignette and the kill "impact frame".
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec2 shock_uv = vec2(0.5);
uniform float shock_r = 0.0;
uniform float shock_s = 0.0;
uniform float split = 0.0;
uniform float hurt = 0.0;
uniform float impact = 0.0;
uniform float gray = 0.0;
uniform float aspect = 1.7777;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - shock_uv;
	d.x *= aspect;
	float l = length(d);
	float ring = smoothstep(0.10, 0.0, abs(l - shock_r));
	uv -= normalize(d + vec2(0.0001)) * ring * shock_s * 0.035;
	vec2 c = (uv - 0.5) * split * 0.02;
	vec3 col = vec3(textureLod(screen, uv + c, 0.0).r, textureLod(screen, uv, 0.0).g, textureLod(screen, uv - c, 0.0).b);
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(lum), gray);
	col = mix(col, mix(vec3(0.62, 0.05, 0.10), vec3(1.0, 0.96, 0.88), step(0.30, lum)), impact);
	float v = length((SCREEN_UV - 0.5) * vec2(1.15, 1.0));
	col *= 1.0 - smoothstep(0.38, 0.85, v) * 0.65;
	col = mix(col, vec3(0.75, 0.06, 0.08), smoothstep(0.30, 0.75, v) * hurt);
	COLOR = vec4(col, 1.0);
}
