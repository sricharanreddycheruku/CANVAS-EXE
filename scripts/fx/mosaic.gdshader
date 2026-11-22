shader_type canvas_item;
// Pixelates whatever is under it into square blocks lined up with the canvas grid.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float block = 16.0;
uniform vec2 origin = vec2(56.0, 30.0);

void fragment() {
	vec2 size = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 p = SCREEN_UV * size - origin;
	p = floor(p / block) * block + block * 0.5 + origin;
	COLOR = texture(screen_tex, p / size);
}
