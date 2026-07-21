// planet_shader.glsl - адаптированный под r3d/raylib из Shadertoy
#pragma surface opaque shadow

uniform int planetType;  // DESERT=0, TROPICAL=1, SUBTROPICAL=2, ICE=3, FOREST=4, VOLCANIC=5, OCEAN=6, LAVA=7
uniform float u_time;
uniform vec3 u_rotation;

const float PI = 3.14159265359;
const int NUM_NOISE_OCTAVES = 10;

// ============== noise part =================
float hash(float p) { 
    p = fract(p * 0.011); 
    p *= p + 7.5; 
    p *= p + p; 
    return fract(p); 
}

float noise(vec3 x) {
    const vec3 step = vec3(110, 241, 171);
    vec3 i = floor(x);
    vec3 f = fract(x);
    float n = dot(i, step);
    vec3 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(hash(n + dot(step, vec3(0, 0, 0))), 
                      hash(n + dot(step, vec3(1, 0, 0))), u.x),
                   mix(hash(n + dot(step, vec3(0, 1, 0))), 
                      hash(n + dot(step, vec3(1, 1, 0))), u.x), u.y),
               mix(mix(hash(n + dot(step, vec3(0, 0, 1))), 
                      hash(n + dot(step, vec3(1, 0, 1))), u.x),
                   mix(hash(n + dot(step, vec3(0, 1, 1))), 
                      hash(n + dot(step, vec3(1, 1, 1))), u.x), u.y), u.z);
}

float fbm(vec3 x) {   
    float H = 1.0;
    float G = exp2(-H);
    float f = 1.0;
    float a = 0.6;
    float t = 0.0;
    for(int i = 0; i < NUM_NOISE_OCTAVES; i++) {
        t += a * noise(f * x);
        f *= 2.0;
        a *= G;
    }
    return t;
}

float max3(vec3 v) {
    return max(max(v.x, v.y), v.z);
}

// ----------------------------------------------------------------------------
// Функция получения цветовой палитры в зависимости от типа планеты
// ----------------------------------------------------------------------------
void getPlanetPalette(out vec3 col_top, out vec3 col_bot, out vec3 col_mid1, out vec3 col_mid2, out vec3 col_mid3) {
    if (planetType == 0) { // DESERT - пустынная
        col_top = vec3(0.95, 0.85, 0.65);
        col_bot = vec3(0.35, 0.25, 0.20);
        col_mid1 = vec3(0.70, 0.55, 0.35);
        col_mid2 = vec3(0.80, 0.65, 0.45);
        col_mid3 = vec3(0.55, 0.45, 0.30);
    }
    else if (planetType == 1) { // TROPICAL - тропическая
        col_top = vec3(0.85, 0.95, 0.70);
        col_bot = vec3(0.05, 0.25, 0.15);
        col_mid1 = vec3(0.30, 0.70, 0.30);
        col_mid2 = vec3(0.20, 0.55, 0.25);
        col_mid3 = vec3(0.40, 0.80, 0.35);
    }
    else if (planetType == 2) { // SUBTROPICAL - субтропическая
        col_top = vec3(0.80, 0.85, 0.70);
        col_bot = vec3(0.10, 0.30, 0.20);
        col_mid1 = vec3(0.50, 0.70, 0.40);
        col_mid2 = vec3(0.35, 0.60, 0.35);
        col_mid3 = vec3(0.60, 0.75, 0.45);
    }
    else if (planetType == 3) { // ICE - ледяная
        col_top = vec3(0.95, 0.95, 1.00);
        col_bot = vec3(0.40, 0.45, 0.55);
        col_mid1 = vec3(0.70, 0.75, 0.85);
        col_mid2 = vec3(0.60, 0.65, 0.80);
        col_mid3 = vec3(0.80, 0.85, 0.95);
    }
    else if (planetType == 4) { // FOREST - лесная
        col_top = vec3(0.70, 0.85, 0.60);
        col_bot = vec3(0.10, 0.25, 0.10);
        col_mid1 = vec3(0.25, 0.55, 0.25);
        col_mid2 = vec3(0.35, 0.65, 0.30);
        col_mid3 = vec3(0.20, 0.45, 0.20);
    }
    else if (planetType == 5) { // VOLCANIC - вулканическая
        col_top = vec3(0.70, 0.45, 0.30);
        col_bot = vec3(0.20, 0.15, 0.10);
        col_mid1 = vec3(0.45, 0.30, 0.20);
        col_mid2 = vec3(0.55, 0.35, 0.25);
        col_mid3 = vec3(0.35, 0.25, 0.15);
    }
    else if (planetType == 6) { // OCEAN - океаническая
        col_top = vec3(0.30, 0.70, 0.85);
        col_bot = vec3(0.02, 0.10, 0.25);
        col_mid1 = vec3(0.10, 0.35, 0.55);
        col_mid2 = vec3(0.15, 0.45, 0.65);
        col_mid3 = vec3(0.05, 0.25, 0.45);
    }
    else if (planetType == 7) { // LAVA - лавовая
        col_top = vec3(1.00, 0.60, 0.20);
        col_bot = vec3(0.25, 0.15, 0.10);
        col_mid1 = vec3(0.65, 0.35, 0.20);
        col_mid2 = vec3(0.80, 0.45, 0.25);
        col_mid3 = vec3(0.50, 0.30, 0.15);
    }
    else { // DEFAULT - стандартная (как в оригинале)
        col_top = vec3(1.0, 1.0, 1.0);
        col_bot = vec3(0.0, 0.0, 0.0);
        col_mid1 = vec3(0.1, 0.4, 0.0);
        col_mid2 = vec3(0.3, 0.5, 0.6);
        col_mid3 = vec3(0.2, 0.4, 0.9);
    }
}

// ----------------------------------------------------------------------------
// Основная функция цвета на основе fbm
// ----------------------------------------------------------------------------
vec3 getFbmColor(vec3 point) {
    // Трансформируем точку как в оригинальном Shadertoy
    vec3 sphere = vec3(0.0, 1.0, 6.0);
    vec3 r_to_c = point - sphere;
    
    float theta = u_time * 0.15;
    float alpha = PI / 3.0;
    
    mat3 rot = mat3(
        cos(theta), 0, sin(theta),
        0, 1, 0,
        -sin(theta), 0, cos(theta)
    );
    
    mat3 rot2 = mat3(
        cos(alpha), sin(alpha), 0,
        -sin(alpha), cos(alpha), 0,
        0, 0, 1
    );
    
    r_to_c = rot2 * rot * r_to_c;
    vec3 transformedPoint = sphere + r_to_c;
    
    // Вычисляем fbm шум в 3 этапа
    vec3 q = vec3(0.0);
    vec3 r = vec3(0.0);
    float v = 0.0;
    
    q = vec3(fbm(transformedPoint + 0.025 * u_time), 
             fbm(transformedPoint), 
             fbm(transformedPoint));
    
    r = vec3(fbm(transformedPoint + 1.0 * q + 0.05 * u_time), 
             fbm(transformedPoint + q), 
             fbm(transformedPoint + q));
    
    v = fbm(transformedPoint + 5.0 * r + u_time * 0.005);
    
    // Получаем цветовую палитру в зависимости от типа планеты
    vec3 col_top, col_bot, col_mid1, col_mid2, col_mid3;
    getPlanetPalette(col_top, col_bot, col_mid1, col_mid2, col_mid3);
    
    // Смешиваем mid цвет
    vec3 col_mid = mix(col_mid1, col_mid2, clamp(r, 0.0, 1.0));
    col_mid = mix(col_mid, col_mid3, clamp(q, 0.0, 1.0));
    
    // Вычисляем позицию между top и bot цветами
    float pos = v * 2.0 - 1.0;
    vec3 color = mix(col_mid, col_top, clamp(pos, 0.0, 1.0));
    color = mix(color, col_bot, clamp(-pos, 0.0, 1.0));
    
    // Нормализуем цвет
    color = color / max3(color);
    
    // Финальная обработка яркости
    color = (clamp((0.4 * pow(v, 3.0) + pow(v, 2.0) + 0.5 * v), 0.0, 1.0) * 0.9 + 0.1) * color;
    
    return color;
}

// ----------------------------------------------------------------------------
// Основная функция фрагментного шейдера
// ----------------------------------------------------------------------------
void fragment() {
    // Получаем нормаль и позицию
    vec3 normal = normalize(POSITION);
    
    // Создаем 3D точку, масштабируя нормаль для получения крупных ландшафтных форм
    vec3 point = normal * 2.5;
    
    // Получаем цвет на основе fbm текстуры и типа планеты
    vec3 col = getFbmColor(point);
    
    // Освещение
    vec3 lightDir = normalize(vec3(1.0, 0.707, 1.0));
    float diffuse = max(0.0, dot(normal, lightDir));
    float ambient = 0.25;
    
    // Добавляем специальные эффекты для некоторых типов планет
    if (planetType == 5 || planetType == 7) { // VOLCANIC или LAVA
        float pulse = 0.5 + 0.5 * sin(u_time * 2.0);
        col += vec3(pulse * 0.15, pulse * 0.08, pulse * 0.04);
        ambient += 0.1;
    }
    
    if (planetType == 3) { // ICE
        float sparkle = step(0.95, fract(noise(normal * 10.0) * 100.0));
        col += vec3(sparkle * 0.2);
    }
    
    if (planetType == 6) { // OCEAN
        float specular = pow(max(0.0, dot(normal, lightDir)), 30.0);
        col += vec3(specular * 0.3);
    }
    
    col *= clamp(diffuse + ambient, 0.0, 1.0);
    
    // Gamma correction
    col = pow(col, vec3(0.4545));
    
    ALBEDO = col;
}
