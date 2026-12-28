#version 440
// Вода HYDRO (Nodes, NdHub.qml): поле квадратных точек. У поверхности ярко, ниже гаснет и мерцает; волна и наклон —
// те же формулы, что у числа на воде (NdHub.surface). Струя сверху раздвигает воду вокруг своего столбца.
// Сборка: just shaders-widgets
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float cols;
    float rows;
    float full;     // доля шага, занятая точкой
    float level;    // строка поверхности, от верха
    float t;        // секунды
    float amp;      // высота волны, точек
    float tip;      // наклон поверхности, точек на столбец
    float at;       // столбец струи
    float pour;     // насколько раздвинута вода, 0…1
    float fall;     // секунд с начала струи; < 0 — струи нет
    vec4 ink;
};
float hash(vec2 p) { return fract(sin(p.x * 127.1 + p.y * 311.7) * 43758.5453); }
void main() {
    vec2 g = qt_TexCoord0 * vec2(cols, rows), c = floor(g), f = g - c;
    if (f.x > full || f.y > full) { fragColor = vec4(0.0); return; }
    float top = level + (c.x - cols * 0.5) * tip
        + amp * (sin(c.x * 0.31 + t * 1.9) * 0.6 + sin(c.x * 0.13 - t * 1.25) * 0.4);
    float off = abs(c.x - at);
    top += pour * (rows - level) * 0.92 * pow(max(0.0, 1.0 - off / 6.0), 2.2);          // воронка
    top -= pour * 3.0 * exp(-pow((off - 8.0) / 3.0, 2.0));                              // валик у её края
    float d = c.y - floor(top), a = 0.0;
    if (d >= 0.0) {
        float deep = d / max(1.0, rows - level);
        a = d < 1.0 ? 0.86 : mix(0.5, 0.05, pow(min(1.0, deep * 1.25), 0.7));
        float h = hash(c), blink = sin(t * (0.8 + h * 2.2) + h * 40.0);
        a *= 1.0 + 0.42 * blink * smoothstep(0.02, 0.3, deep);
        a = max(a, 0.045);
    }
    if (fall >= 0.0 && c.x == at) {                                                     // струя: квадраты падают
        float y = c.y - floor(fall * 62.0);
        if (y <= 0.0 && c.y < rows && y > -62.0 * 0.95 && hash(vec2(3.0, y)) > 0.55) a = 1.0;
    }
    fragColor = vec4(ink.rgb, 1.0) * clamp(a, 0.0, 1.0) * qt_Opacity;
}
