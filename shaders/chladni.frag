#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2 uResolution; // float 0, 1
uniform float uTime;      // float 2
uniform float uN;         // float 3
uniform float uM;         // float 4
uniform float uMorph;     // float 5

out vec4 fragColor;

float hash(vec2 p) {
  return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void main() {
  vec2 fragCoord = FlutterFragCoord().xy;
  vec2 uv = (fragCoord - 0.5 * uResolution) / min(uResolution.x, uResolution.y) * 2.0;

  // Continuous non-integer breathing driven by uMorph & uTime
  float breathe = sin(uTime * 0.8) * 0.25 * uMorph;
  float n = uN + breathe;
  float m = uM - breathe;

  // Square Chladni plate wave displacement w
  float pi = 3.14159265359;
  float w = cos(n * pi * uv.x) * cos(m * pi * uv.y)
          - cos(m * pi * uv.x) * cos(n * pi * uv.y);

  float absW = abs(w);

  // Exponential neon glow along nodal set (|w| ≈ 0)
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

  fragColor = vec4(color, 1.0);
}
