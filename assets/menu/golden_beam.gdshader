shader_type canvas_item;

uniform vec4 beam_color : source_color = vec4(0.95, 0.74, 0.32, 0.55);

void fragment() {
	float dx = abs(UV.x - 0.5) * 2.0;
	float dy = abs(UV.y - 0.5) * 2.0;
	float horiz = pow(max(0.0, 1.0 - dx), 2.2);
	float vert = pow(max(0.0, 1.0 - dy), 1.8);
	float core = exp(-dy * 4.5) * exp(-dx * 1.8) * 0.45;
	float alpha = clamp(horiz * vert + core, 0.0, 1.0) * beam_color.a;
	COLOR = vec4(beam_color.rgb, alpha);
}
