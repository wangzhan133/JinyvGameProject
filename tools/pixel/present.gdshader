shader_type canvas_item;
render_mode unshaded;

// 只移动一次合成好的地形。边缘保留最后一个纹素，避免出现一条空隙。
uniform vec2 pan;
void fragment() {
	vec2 uv = UV - pan * TEXTURE_PIXEL_SIZE;
	COLOR = texture(TEXTURE, clamp(uv, .5 * TEXTURE_PIXEL_SIZE, 1. - .5 * TEXTURE_PIXEL_SIZE));
	COLOR.a = 1.; // Terrain.a 仅供光照区分反光面，不是场景透明度。
}
