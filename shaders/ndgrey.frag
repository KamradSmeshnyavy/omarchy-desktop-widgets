#version 300 es
// Серый экран при низком заряде (Nodes, NdLow.qml). Это шейдер Hyprland, а не Qt: qsb ему не нужен.
precision highp float;
in vec2 v_texcoord;
uniform sampler2D tex;
layout(location = 0) out vec4 fragColor;
void main() {
    vec4 c = texture(tex, v_texcoord);
    fragColor = vec4(vec3(dot(c.rgb, vec3(0.2126, 0.7152, 0.0722))), c.a);
}
