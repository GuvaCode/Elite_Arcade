#pragma usage unlit

uniform float u_speed;
uniform vec3 u_emissive_color;
uniform float u_time;

varying float v_height;

void vertex() {
    v_height = clamp(POSITION.y, 0.0, 1.0);
}

void fragment() {
    float fade = 1.0 - v_height;
    float pulse = 0.8 + 0.2 * sin(u_time * 12.0 + v_height * 6.0);

    vec3 hot = u_emissive_color * 1.5 + vec3(0.3, 0.3, 0.3);
    vec3 cool = u_emissive_color * 0.4;

    vec3 col = mix(cool, hot, fade) * pulse * u_speed;

    float alpha = fade * fade * u_speed;

    EMISSION = col;
    ALPHA = clamp(alpha, 0.0, 1.0);
    ALBEDO = vec3(0.0);
}
