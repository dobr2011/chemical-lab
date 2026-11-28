shader_type canvas_item;
uniform vec4 liquid_color : source_color = vec4(0.3, 0.7, 0.9, 1.0);
uniform float fill = 0.0;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	// Заменяем только окрашенную жидкость нарисованной колбы.
	if (p.x > 461.0 && p.x < 525.0 && p.y > 428.0 && p.y < 482.0 && c.r > c.g * 1.2 && c.r > c.b * 1.1) {
		vec3 tint = p.y > 464.0 - fill * 28.0 ? liquid_color.rgb : vec3(0.23, 0.32, 0.39);
		c.rgb = tint * (0.65 + c.r * 0.5);
	}
	// У пустой колбы нет огня. Саму горелку и подставку сохраняем.
	if (fill < 0.001 && p.x > 484.0 && p.x < 501.0 && p.y > 483.0 && p.y < 508.0) {
		c = texture(TEXTURE, UV + vec2(-50.0 * TEXTURE_PIXEL_SIZE.x, 0.0));
	}
	COLOR = c;
}
