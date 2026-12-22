#version 440
// «Расшифровка» окна HEX (HxBreach.qml): окно закрыто клетками с шестнадцатеричными цифрами, клетки открываются волной из
// левого верхнего угла; у края волны цифры яркие и часто меняются. away = 1 — закрытие: клетки уходят из правого нижнего
// угла, фон пропадает сразу, цифра гаснет следом. Цифры — лента atlas (16 знаков 0…f, hex-atlas.png).
// Сборка: just shaders-widgets.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    vec2 cell;
    float k;      // 0 — закрыто, 1 — открыто
    float seed;
    float away;
    vec4 bg;
    vec4 ink;
    vec4 hot;
};
layout(binding = 1) uniform sampler2D atlas;

float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    vec2 c = floor(p / cell), f = fract(p / cell), n = max(vec2(1.0), floor(size / cell));
    // когда откроется клетка: волна по диагонали и свой разброс
    float when = 0.62 * (c.x / n.x * 0.6 + c.y / n.y * 0.4) + 0.38 * hash(c + seed);
    if (away > 0.5) when = 1.0 - 0.62 * (c.x / n.x * 0.6 + c.y / n.y * 0.4) - 0.38 * hash(c + seed);
    float left = when - (k * (away > 0.5 ? 1.32 : 1.02) - 0.01);
    float ash = away > 0.5 ? clamp(1.0 + left / 0.3, 0.0, 1.0) : 0.0;
    if (left <= 0.0 && ash <= 0.0) { fragColor = vec4(0.0); return; }
    float edge = 1.0 - smoothstep(0.0, 0.22, left);
    float beat = floor(k * 14.0 * (0.3 + edge));
    float digit = floor(hash(c + seed + beat * 17.0) * 16.0);
    float glyph = texture(atlas, vec2((digit + f.x) / 16.0, f.y)).r * step(hash(c + 5.0), 0.35 + edge);
    vec3 col = mix(bg.rgb, mix(ink.rgb, hot.rgb, edge * edge), glyph * (0.22 + 0.78 * edge));
    if (left <= 0.0) { fragColor = vec4(mix(ink.rgb, hot.rgb, ash), 1.0) * glyph * ash * qt_Opacity; return; }
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
