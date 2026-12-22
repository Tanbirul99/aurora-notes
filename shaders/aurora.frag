#version 460 core

#include <flutter/runtime_effect.glsl>

// Aurora Notes background: three drifting aurora curtains (green, blue,
// purple) with soft light orbs for depth and a fine static film grain.
// Uniform order must match AuroraBackground's setFloat calls.

uniform vec2 uSize;        // 0, 1
uniform float uTime;       // 2
uniform vec3 uBase;        // 3, 4, 5
uniform vec3 uGreen;       // 6, 7, 8
uniform vec3 uBlue;        // 9, 10, 11
uniform vec3 uPurple;      // 12, 13, 14
uniform float uDark;       // 15  (1 = dark theme, 0 = light theme)
uniform float uIntensity;  // 16

out vec4 fragColor;

float hash21(vec2 p) {
  p = fract(p * vec2(234.34, 435.345));
  p += dot(p, p + 34.23);
  return fract(p.x * p.y);
}

float vnoise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  float a = hash21(i);
  float b = hash21(i + vec2(1.0, 0.0));
  float c = hash21(i + vec2(0.0, 1.0));
  float d = hash21(i + vec2(1.0, 1.0));
  return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
  float v = 0.0;
  float a = 0.5;
  mat2 m = mat2(1.6, 1.2, -1.2, 1.6);
  for (int i = 0; i < 4; i++) {
    v += a * vnoise(p);
    p = m * p;
    a *= 0.5;
  }
  return v;
}

// One aurora curtain: a bright lower edge with a long soft glow rising
// upwards, broken into fine vertical rays that drift sideways.
float curtain(vec2 p, float t, float baseY, float amp, float width, float seed) {
  float warp = fbm(vec2(p.x * 0.9 + seed, t * 0.35 + seed)) - 0.5;
  float y = baseY + amp * sin(p.x * 1.4 + t * 0.6 + seed * 3.1) + warp * 0.45;
  float d = p.y - y;
  float above = exp(-(d * d) / (width * width * 3.2));
  float below = exp(-(d * d) / (width * width * 0.3));
  float shape = d < 0.0 ? above : below;
  float rays = 0.4 + 0.6 * vnoise(vec2(p.x * 18.0 + seed * 7.0 + warp * 4.0, t * 0.8));
  return shape * rays;
}

float orb(vec2 p, vec2 c, float r) {
  vec2 d = p - c;
  return exp(-dot(d, d) / (r * r));
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 uv = frag / uSize;
  float aspect = uSize.x / uSize.y;
  vec2 p = vec2(uv.x * aspect, uv.y);
  float t = uTime;

  float g = curtain(p, t, 0.30, 0.06, 0.07, 1.3);
  float b = curtain(p, t * 0.8, 0.50, 0.08, 0.06, 4.7);
  float v = curtain(p, t * 1.1, 0.68, 0.05, 0.05, 9.2);

  vec2 o1 = vec2(aspect * (0.12 + 0.10 * sin(t * 0.21)), 0.10 + 0.06 * cos(t * 0.17));
  vec2 o2 = vec2(aspect * (0.92 + 0.08 * cos(t * 0.19)), 0.82 + 0.07 * sin(t * 0.23));
  vec2 o3 = vec2(aspect * (0.50 + 0.25 * sin(t * 0.11)), 1.05);
  float ob = orb(p, o1, 0.34);
  float op = orb(p, o2, 0.38);
  float og = orb(p, o3, 0.32);

  vec3 glow = uGreen * (g * 1.0 + og * 0.22)
            + uBlue * (b * 0.8 + ob * 0.26)
            + uPurple * (v * 0.85 + op * 0.30);
  glow *= uIntensity;

  // Dark: additive light on deep green-black. Tone-mapped, then a gamma
  // push keeps the sky deep so the ribbons stand out instead of fogging.
  vec3 darkCol = 1.0 - exp(-(uBase + glow * 0.85) * 1.25);
  darkCol = pow(darkCol, vec3(1.25));
  float vig = smoothstep(1.25, 0.2, length(uv - vec2(0.5, 0.45)));
  darkCol *= mix(0.5, 1.0, vig);

  // Light: tinted washes over misty mint-white, never blown out.
  vec3 lightCol = uBase;
  lightCol = mix(lightCol, uGreen, clamp(g * 0.40 + og * 0.26, 0.0, 1.0) * uIntensity);
  lightCol = mix(lightCol, uBlue, clamp(b * 0.24 + ob * 0.24, 0.0, 1.0) * uIntensity);
  lightCol = mix(lightCol, uPurple, clamp(v * 0.26 + op * 0.26, 0.0, 1.0) * uIntensity);

  vec3 col = mix(lightCol, darkCol, uDark);

  // Static film grain (doesn't flicker).
  float grain = hash21(frag) - 0.5;
  col += grain * mix(0.022, 0.030, uDark);

  fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
