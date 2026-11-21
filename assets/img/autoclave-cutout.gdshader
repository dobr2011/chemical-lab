shader_type canvas_item;

void fragment() {
	vec3 pixel = texture(TEXTURE, UV).rgb;
	float brightness = max(pixel.r, max(pixel.g, pixel.b));
	COLOR.a *= smoothstep(0.025, 0.055, brightness);
}
