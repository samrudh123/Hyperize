// One firework (Firework.qml, New Year): every spark is a quad placed HERE,
// on the GPU — QML only moves `age`. The mesh is a GridMesh of 1 × (2N-1)
// cells = 2N rows of two vertices: rows 2i / 2i+1 are spark i's tail / head,
// and the cells between two sparks are thrown away in firework.frag.
// Compile after editing (then RESTART qs, a .qsb is cached by its path):
//   /usr/lib/qt6/bin/qsb --qt6 -o firework.vert.qsb firework.vert
//   /usr/lib/qt6/bin/qsb --qt6 -o firework.frag.qsb firework.frag
#version 440
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out float vRow;
layout(location = 1) out float vSide;     // -1..1 across the streak
layout(location = 2) out vec4 vCol;       // rgb, brightness
layout(location = 3) out vec2 vGeo;       // streak length, half width (px)

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float age;           // seconds since it went off
    float life;
    float mode;          // 0 peony  1 ring  2 willow  3 "2027"  4 rocket
    float count;         // N sparks
    float radius;        // px (mode 3: px per glyph unit)
    float seed;
    float solid;         // 0 = pure light … 1 = opaque sparks (light themes)
    vec2 origin;
    vec2 target;         // rocket: where it bursts
    vec4 colA;
    vec4 colB;
};

const float TAU = 6.2831853;
float hash(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}
float h(float i, float k) { return hash(vec2(i * 1.37 + 3.1, k * 17.3 + seed)); }

// the strokes of 2, 0 and 7 in a 1 × 1.5 box, u = 0..1 along the pen
vec2 glyph(int d, float u) {
    if (d == 0) return vec2(0.5 + 0.42 * cos(u * TAU), 0.75 + 0.70 * sin(u * TAU));
    if (d == 7) return u < 0.36 ? mix(vec2(0.08, 0.05), vec2(0.92, 0.05), u / 0.36)
                                : mix(vec2(0.92, 0.05), vec2(0.36, 1.45), (u - 0.36) / 0.64);
    if (u < 0.45) {
        float a = mix(3.1416, 6.8832, u / 0.45);
        return vec2(0.5 + 0.4 * cos(a), 0.45 + 0.4 * sin(a));
    }
    if (u < 0.76) return mix(vec2(0.83, 0.676), vec2(0.1, 1.45), (u - 0.45) / 0.31);
    return mix(vec2(0.1, 1.45), vec2(0.92, 1.45), (u - 0.76) / 0.24);
}

vec2 rocketAt(float s) {
    s = clamp(s, 0.0, 1.0);
    return vec2(mix(origin.x, target.x, s) + 5.0 * sin(s * 9.0 + seed) * (1.0 - s),
                mix(origin.y, target.y, 1.0 - (1.0 - s) * (1.0 - s)));
}

vec2 at(float i, float t) {
    t = max(t, 0.0);
    if (mode > 3.5) {                                   // rocket: sparks shed on the way
        if (i > count - 1.5) return rocketAt(t / life);
        float ti = life * 0.95 * i / count;
        float dt = max(t - ti, 0.0);
        return rocketAt(ti / life) + vec2((h(i, 1.0) - 0.5) * 34.0, 26.0 + 50.0 * h(i, 2.0)) * dt;
    }
    if (mode > 2.5) {                                   // the year, written in sparks
        float per = count / 4.0;
        float k = floor(i / per);
        float u = (mod(i, per) + 0.5) / per;
        int d = k == 1.0 ? 0 : (k == 3.0 ? 7 : 2);
        vec2 g = glyph(d, u) + vec2(k * 1.28 - 2.42, -0.75);
        vec2 to = origin + g * radius + (vec2(h(i, 1.0), h(i, 2.0)) - 0.5) * 7.0;
        float e = 1.0 - exp(-4.2 * t);
        vec2 p = mix(origin, to, e);
        float dt = max(t - (life - 3.2 + 1.3 * h(i, 3.0)), 0.0);
        return p + vec2((h(i, 4.0) - 0.5) * 60.0 * dt, 170.0 * dt * dt);
    }
    vec2 dir;
    float k = 2.3, g = 34.0;
    if (mode > 0.5 && mode < 1.5) {                     // a tilted ring around a small core
        float a = TAU * i / count;
        float tilt = 0.35 + 0.5 * hash(vec2(seed, 2.0));
        float r = TAU * hash(vec2(seed, 5.0));
        vec2 q = vec2(cos(a), sin(a) * tilt);
        dir = mat2(cos(r), sin(r), -sin(r), cos(r)) * q;
        if (mod(i, 4.0) < 0.5) dir = 0.45 * vec2(cos(a * 7.0), sin(a * 7.0)) * h(i, 1.0);
    } else {                                            // a ball of sparks seen from the side
        float z = 2.0 * h(i, 1.0) - 1.0;
        float a = TAU * h(i, 2.0);
        dir = sqrt(1.0 - z * z) * vec2(cos(a), sin(a)) * (0.88 + 0.24 * h(i, 3.0));
        if (mode > 1.5) { k = 1.5; g = 62.0; }
    }
    return origin + dir * radius * (1.0 - exp(-k * t)) + vec2(0.0, 0.5 * g * t * t);
}

void main() {
    float row = floor(qt_MultiTexCoord0.y * (2.0 * count - 1.0) + 0.5);
    float i = floor(row / 2.0);
    float head = row - 2.0 * i;
    float side = qt_MultiTexCoord0.x * 2.0 - 1.0;

    float trail = mode > 3.5 ? 0.05 : mode > 2.5 ? 0.06 : mode > 1.5 ? 0.34 : 0.13;
    float w = 4.2;                                      // half width with the glow
    float bright;
    float end = life * (0.72 + 0.28 * h(i, 6.0));
    vec3 col = mix(colA.rgb, colB.rgb, step(0.6, h(i, 7.0)));

    if (mode > 3.5) {
        bool lead = i > count - 1.5;
        float dt = age - life * 0.95 * i / count;
        bright = lead ? step(age, life) : (dt < 0.0 ? 0.0 : 0.75 * max(0.0, 1.0 - dt / 0.5));
        w = lead ? 6.0 : 2.8;
    } else if (mode > 2.5) {
        float fall = age - (life - 3.2 + 1.3 * h(i, 3.0));
        float tw = 0.78 + 0.22 * sin(age * (5.0 + 7.0 * h(i, 8.0)) + TAU * h(i, 9.0));
        bright = min(1.0, age * 5.0) * tw * (fall > 0.0 ? max(0.0, 1.0 - fall / 1.8) : 1.0);
        w = 7.5;
    } else {
        float x = clamp(age / end, 0.0, 1.0);
        bright = 1.0 - x * x * x;
        // crackle as they burn out
        if (x > 0.6) bright *= 0.45 + 0.55 * step(0.45, hash(vec2(i, floor(age * 22.0) + seed)));
        w = mix(5.2, 3.2, x);
    }

    vec2 p1 = at(i, age);
    vec2 p0 = at(i, age - trail);
    vec2 d = p1 - p0;
    float len = length(d);
    d = len > 0.01 ? d / len : vec2(1.0, 0.0);
    vec2 p = head > 0.5 ? p1 + d * w : p0 - d * w;
    p += vec2(-d.y, d.x) * side * w;

    vRow = row;
    vSide = side;
    vCol = vec4(col, bright);
    vGeo = vec2(len, w);
    gl_Position = qt_Matrix * vec4(p, 0.0, 1.0);
}
