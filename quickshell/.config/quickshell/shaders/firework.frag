// A spark: a hot head, a fading tail and a soft glow (firework.vert has the
// geometry). Light, not paint: the alpha is lower than the colour, so what is
// under it shows through and brightens. Compile: see firework.vert.
#version 440
layout(location = 0) in float vRow;
layout(location = 1) in float vSide;
layout(location = 2) in vec4 vCol;
layout(location = 3) in vec2 vGeo;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float age;
    float life;
    float mode;
    float count;
    float radius;
    float seed;
    float solid;
    vec2 origin;
    vec2 target;
    vec4 colA;
    vec4 colB;
};

void main() {
    if (mod(floor(vRow), 2.0) > 0.5 || vCol.a <= 0.003) discard;   // between two sparks
    float len = vGeo.x, w = vGeo.y;
    float s = fract(vRow) * (len + 2.0 * w) - w;                   // px along, 0 = tail, len = head
    float along = s - clamp(s, 0.0, len);
    float d = length(vec2(along, vSide * w)) / w;                  // 0 core … 1 edge
    float k = len > 0.5 ? clamp(s / len, 0.0, 1.0) : 1.0;
    float glow = pow(max(0.0, 1.0 - d), 2.0);
    float core = smoothstep(0.42, 0.12, d);
    float a = (0.55 * glow + core) * mix(0.06, 1.0, k * k) * vCol.a;
    vec3 c = mix(vCol.rgb, vec3(1.0), 0.55 * core * k * (1.0 - solid));
    a = min(a, 1.0) * qt_Opacity;
    fragColor = vec4(c * a, a * mix(0.4, 1.0, solid));
}
