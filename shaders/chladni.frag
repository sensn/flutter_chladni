#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2  uResolution; // float 0, 1
uniform float uTime;       // float 2
uniform float uN;          // float 3  square: x-mode | circular: radial index
uniform float uM;          // float 4  square: y-mode | circular: angular index
uniform float uMorph;      // float 5
uniform float uPlate;      // float 6  0 = square physics, 1 = circular Bessel physics
uniform float uMask;       // float 7  0 = fullscreen, 1 = circular disk mask

out vec4 fragColor;

const float PI = 3.14159265359;

float hash(vec2 p) {
  return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

// ---------- SQUARE PLATE: sin-sin Chladni variant ----------
float squareMode(vec2 uv, float n, float m) {
  return sin(m * PI * uv.x) * sin(n * PI * uv.y)
       - sin(n * PI * uv.x) * sin(m * PI * uv.y);
}

// ---------- CIRCULAR PLATE: Bessel modes ----------
float besselJ(float m, float x) {
  const int N = 24;
  float s = 0.0;
  for (int i = 0; i < N; i++) {
    float t = (float(i) + 0.5) * PI / float(N);
    s += cos(m * t - x * sin(t));
  }
  return s / float(N);
}

float besselZero(float m, float n) {
  float beta = (n + m * 0.5 - 0.25) * PI;
  return beta - (4.0 * m * m - 1.0) / (8.0 * beta);
}

float circularMode(vec2 uv, float radial, float m) {
  float r = length(uv);
  float theta = atan(uv.y, uv.x);
  float k = besselZero(m, radial);
  return besselJ(m, k * r) * cos(m * theta);
}

void main() {
  vec2 fragCoord = FlutterFragCoord().xy;
  vec2 uv = (fragCoord - 0.5 * uResolution)
          / min(uResolution.x, uResolution.y) * 2.0;

  // Continuous non-integer breathing driven by uMorph & uTime
  float breathe = sin(uTime * 0.8) * 0.25 * uMorph;
  float n = uN + breathe;
  float m = uM - breathe;
  float mC = max(m, 0.0);

  // Crossfade between plate wave equations
  float w = mix(squareMode(uv, n, m), circularMode(uv, n, mC), uPlate);
  float absW = abs(w);

  // Exponential neon glow along nodal set (|w| ~= 0)
  float glow = exp(-8.0 * absW);
  float core = smoothstep(0.06, 0.0, absW);

  // Per-pixel sand grains sticking with probability e^(-20|w|)
  float sandProb = exp(-20.0 * absW);
  float grain = hash(floor(fragCoord * 0.75));
  float twinkle = 0.7 + 0.3 * sin(uTime * 5.0 + grain * 6.2831);
  float sand = step(1.0 - sandProb * 0.45, grain) * twinkle;

  vec3 bg = vec3(0.02, 0.024, 0.06);
  vec3 cyan = vec3(0.0, 0.9, 1.0);
  vec3 magenta = vec3(1.0, 0.18, 0.82);
  vec3 tint = mix(cyan, magenta, 0.5 + 0.5 * sin(uTime * 0.4 + length(uv) * 2.0));

  vec3 color = bg + tint * glow * 0.65 + vec3(0.9, 0.98, 1.0) * core * 0.6;
  color += vec3(1.0, 0.96, 0.88) * sand;

  // ---- Optional circular plate mask + neon rim (driven by uMask) ----
  float r = length(uv);
  float disk = smoothstep(1.0, 0.97, r);
  float rim  = smoothstep(0.03, 0.0, abs(r - 0.98));
  vec3 maskedColor = mix(bg * 0.35, color, disk) + tint * rim * 0.45;
  color = mix(color, maskedColor, uMask);

  fragColor = vec4(color, 1.0);
}
