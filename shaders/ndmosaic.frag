#version 440
// Мозаика Spotify Story (Nodes, NdStory.qml): 20×16 плиток, в каждой — свой кусочек крупно пикселизованной обложки.
// Плитка тусклая и серая, пока её столбец не поднялся до неё: тогда в цвете. Над столбцом висит
// светлая плитка — пик, он падает медленнее. В такт вся мозаика на миг ярче.
// Появление: плитки слетаются справа сверху, каждая в свой миг. Сборка: just shaders-widgets
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float fill;     // доля шага, занятая плиткой
    float come;     // 0…1 — появление
    float beat;     // 0…1 — вспышка
    float dim;      // яркость погасших плиток
    vec4 back;      // фон окна
    vec4 l0; vec4 l1; vec4 l2; vec4 l3; vec4 l4;    // высоты двадцати столбцов, 0…1
    vec4 p0; vec4 p1; vec4 p2; vec4 p3; vec4 p4;    // их пики
    vec4 cap;       // цвет пика
};
layout(binding = 1) uniform sampler2D source;
const vec2 N = vec2(20.0, 16.0);
float hash(vec2 p) { return fract(sin(p.x * 127.1 + p.y * 311.7) * 43758.5453); }
float col(float x) {
    int i = int(x), k = i / 4;
    vec4 v = k == 0 ? l0 : k == 1 ? l1 : k == 2 ? l2 : k == 3 ? l3 : l4;
    return v[i - k * 4];
}
float peak(float x) {
    int i = int(x), k = i / 4;
    vec4 v = k == 0 ? p0 : k == 1 ? p1 : k == 2 ? p2 : k == 3 ? p3 : p4;
    return v[i - k * 4];
}
void main() {
    vec2 g = qt_TexCoord0 * N, c = floor(g), f = g - c;
    // появление: столбец ждёт очереди (справа налево), плитка падает на место сверху
    float wait = (1.0 - c.x / N.x) * 0.35 + hash(c) * 0.3;
    float p = clamp((come - wait) / 0.35, 0.0, 1.0);
    p = 1.0 - pow(1.0 - p, 3.0);
    float size = fill * mix(0.35, 1.0, p);
    vec2 lo = vec2((fill - size) * 0.5, (fill - size) * 0.5 - (1.0 - p) * 0.6);
    vec2 q = f - lo;
    if (p <= 0.0 || q.x < 0.0 || q.y < 0.0 || q.x > size || q.y > size) { fragColor = vec4(0.0); return; }
    vec2 uv = (c + (floor(q / size * 4.0) + 0.5) / 4.0) / N;
    vec3 rgb = texture(source, uv).rgb;
    float grey = dot(rgb, vec3(0.299, 0.587, 0.114));
    float h = N.y * (1.0 - col(c.x));
    float lit = c.y >= floor(h) ? 1.0 : 0.0;
    float top = floor(N.y * (1.0 - peak(c.x)));
    float on = lit < 0.5 && c.y == top && top < N.y ? 1.0 : 0.0;
    vec3 off = mix(back.rgb, mix(vec3(grey), rgb, 0.18 + 0.3 * beat), dim * (1.0 + 0.35 * beat));
    fragColor = vec4(mix(mix(off, rgb * (0.86 + 0.14 * beat), lit), cap.rgb, on), 1.0) * p * qt_Opacity;
}
