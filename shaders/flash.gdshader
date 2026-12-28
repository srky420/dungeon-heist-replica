shader_type canvas_item;
// Hit flash, status tint, and a lift that keeps black fur readable in a dark room.
uniform float flash = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0);
uniform float lift = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 0.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	c.rgb = mix(c.rgb, vec3(0.56, 0.62, 0.78), lift * (1.0 - max(c.r, max(c.g, c.b))));
	c.rgb = mix(c.rgb, c.rgb * tint.rgb + tint.rgb * 0.25, tint.a);
	c.rgb = mix(c.rgb, flash_color.rgb, flash);
	COLOR = c;
}
