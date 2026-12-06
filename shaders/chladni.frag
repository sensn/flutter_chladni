#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2  uResolution;      // float 0, 1
uniform float uTime;            // float 2
uniform float uN;               // float 3  square: x-mode | circular: radial index
uniform float uM;               // float 4  square: y-mode | circular: angular index
uniform float uMorph;           // float 5
uniform float uPlate;           // float 6  0 = square physics, 1 = circular Bessel physics
uniform float uMask;            // float 7  0 = fullscreen, 1 = circular disk mask
uniform vec2  uPointer;         // float 8, 9  live pointer position in pixel coords
uniform float uPointerStrength; // float 10  0.0 = inactive, 1.0 = active touch
uniform float uPinCount;        // float 11  0..4 active pinned nodes
uniform vec2  uPins[4];         // float 12..19  pinned nodal points in pixel coords
uniform float uActivePin;       // float 20  index (0..3) of pin being dragged, or -1.0
uniform float uPinMode;         // float 21  0.0 = nodal clamp, 1.0 = vibrating driver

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
  float minRes = min(uResolution.x, uResolution.y);
  vec2 uv = (fragCoord - 0.5 * uResolution) / minRes * 2.0;

  // Continuous non-integer breathing driven by uMorph & uTime
  float breathe = sin(uTime * 0.8) * 0.25 * uMorph;
  float n = uN + breathe;
  float m = uM - breathe;
  float mC = max(m, 0.0);

  // Crossfade between plate wave equations
  float w = mix(squareMode(uv, n, m), circularMode(uv, n, mC), uPlate);

  // ---- Persistent Draggable Pins: Nodal Clamps (0.0) <-> Vibrating Drivers (1.0) ----
  float pinRings = 0.0;
  float activePinGlow = 0.0;
  for (int i = 0; i < 4; i++) {
    if (float(i) < uPinCount) {
      vec2 pinUv = (uPins[i] - 0.5 * uResolution) / minRes * 2.0;
      float d = length(uv - pinUv);
      float isDragged = 1.0 - step(0.5, abs(float(i) - uActivePin));

      // Clamp physics (w -> 0) vs. Driver physics (continuous outward wave)
      float clampEnv = exp(-d * d * 11.0);
      float wClamped = w * (1.0 - clampEnv * 0.96);
      float driverWave = sin(d * 26.0 - uTime * 8.0 + float(i) * 1.57) * exp(-d * 3.8) * 0.22;
      float wDriven = w + driverWave;
      w = mix(wClamped, wDriven, uPinMode);

      // Ring expands & pulses faster in DRIVER mode or while dragged
      float baseRadius = mix(0.09, 0.135, isDragged);
      float pulseSpeed = mix(3.5, 7.5, uPinMode);
      float pulse = baseRadius + 0.014 * sin(uTime * pulseSpeed + float(i) * 1.5);
      float ring = smoothstep(0.026, 0.0, abs(d - pulse));
      float dotCore = smoothstep(mix(0.025, 0.035, isDragged), 0.0, d);

      pinRings += (ring * 0.75 + dotCore * 0.9) * (1.0 - isDragged);
      activePinGlow += (ring * 0.95 + dotCore * 1.1) * isDragged;
    }
  }

  // ---- Interactive Live Touch / Pointer Damping ----
  vec2 pointerUv = (uPointer - 0.5 * uResolution) / minRes * 2.0;
  float pDist = length(uv - pointerUv);
  float dampEnvelope = exp(-pDist * pDist * 9.0) * uPointerStrength;
  float ripple = sin(pDist * 28.0 - uTime * 10.0) * exp(-pDist * 5.0) * 0.12 * uPointerStrength;
  w = w * (1.0 - dampEnvelope * 0.92) + ripple * (1.0 - dampEnvelope);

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

  // Render idle pins (magenta in clamp mode, warm gold-cyan in driver mode)
  vec3 idlePinColor = mix(mix(magenta, vec3(1.0), 0.35), vec3(0.3, 1.0, 0.85), uPinMode);
  color += idlePinColor * pinRings;
  color += mix(cyan, vec3(1.0), 0.5) * activePinGlow;
  float contactRing = smoothstep(0.035, 0.0, abs(pDist - 0.14)) * uPointerStrength;
  color += vec3(0.4, 1.0, 0.95) * contactRing * 0.55;

  // ---- Optional circular plate mask + neon rim (driven by uMask) ----
  float r = length(uv);
  float disk = smoothstep(1.0, 0.97, r);
  float rim  = smoothstep(0.03, 0.0, abs(r - 0.98));
  vec3 maskedColor = mix(bg * 0.35, color, disk) + tint * rim * 0.45;
  color = mix(color, maskedColor, uMask);

  fragColor = vec4(color, 1.0);
}
