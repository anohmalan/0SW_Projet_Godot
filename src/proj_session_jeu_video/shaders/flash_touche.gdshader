shader_type canvas_item;

uniform vec4 couleur_flash : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float intensite : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	COLOR.rgb = mix(COLOR.rgb, couleur_flash.rgb, intensite * couleur_flash.a);
}
