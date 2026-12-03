shader_type spatial;
render_mode specular_schlick_ggx;

varying vec3 board_pos;

void vertex() {
	board_pos = VERTEX;
}

void fragment() {
	float fine_grain = sin(board_pos.y * 148.0 + sin(board_pos.x * 1.4) * 1.15);
	float broad_grain = sin(board_pos.y * 41.0 + sin(board_pos.z * 3.2 + board_pos.x * 0.8) * 1.0);
	float grain = smoothstep(-0.8, 0.9, 0.60 * fine_grain + 0.40 * broad_grain);
	ALBEDO = mix(vec3(0.130, 0.048, 0.024), vec3(0.327, 0.137, 0.064), grain);
	ROUGHNESS = 0.65;
}
