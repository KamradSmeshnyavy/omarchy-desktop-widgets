#version 440
// Ромб из точек под полосой Spotify Story (Nodes, NdStory.qml): в середине белое пятно, вокруг него — цвет обложки.
// Пятно тянется вверх от низов и вширь от середины спектра. Сборка: just shaders-widgets
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float side;     // точек в ряду
    float full;     // доля шага, занятая точкой
    float t;
    float low;      // 0…1
    float mid;
    float come;     // появление
    vec4 ink;
    vec4 tone;
    vec4 idle;
};
void main() {
    vec2 g = qt_TexCoord0 * side, c = floor(g), f = g - c, p = c - floor(side * 0.5);
    if (f.x > full || f.y > full || abs(p.x) + abs(p.y) > side * 0.5 * come) { fragColor = vec4(0.0); return; }
    float half_ = side * 0.5, bend = sin(p.y * 0.5 + t * 3.1) * 0.7 * (0.3 + mid);
    float d = length(vec2((p.x + bend) / (1.6 + mid * half_ * 0.75), p.y / (1.6 + low * half_ * 0.95)));
    vec4 col = d < 0.62 ? ink : d < 1.0 ? tone : d < 1.35 ? mix(idle, tone, 0.35) : idle;
    fragColor = vec4(col.rgb, 1.0) * qt_Opacity;
}
