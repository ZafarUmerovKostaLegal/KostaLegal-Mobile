#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;
uniform vec4 uRect;
uniform float uRadius;
uniform float uDepth;
uniform float uRefraction;
uniform float uDispersion;
uniform float uBlur;
uniform float uSaturation;
uniform vec4 uTint;
uniform float uRim;
uniform sampler2D uBackdrop;

out vec4 fragColor;

float boxDistance(vec2 p, vec2 halfSize, float radius) {
  vec2 q = abs(p) - halfSize + radius;
  return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - radius;
}

vec2 boxNormal(vec2 p, vec2 halfSize, float radius) {
  vec2 q = abs(p) - halfSize + radius;
  vec2 s = vec2(p.x < 0.0 ? -1.0 : 1.0, p.y < 0.0 ? -1.0 : 1.0);
  if (q.x > 0.0 && q.y > 0.0) {
    return s * normalize(q);
  }
  return q.x > q.y ? vec2(s.x, 0.0) : vec2(0.0, s.y);
}

vec4 backdropAt(vec2 position) {
  vec2 uv = clamp(position / uSize, vec2(0.001), vec2(0.999));
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  return texture(uBackdrop, uv);
}

vec4 frosted(vec2 position) {
  vec4 sum = backdropAt(position) * 2.0;
  float weight = 2.0;
  for (int i = 0; i < 24; i++) {
    float t = (float(i) + 0.5) / 24.0;
    float angle = float(i) * 2.39996323;
    float w = 1.0 - 0.7 * t;
    vec2 offset = vec2(cos(angle), sin(angle)) * sqrt(t) * uBlur;
    sum += backdropAt(position + offset) * w;
    weight += w;
  }
  return sum / weight;
}

void main() {
  vec2 position = FlutterFragCoord().xy;
  vec2 halfSize = uRect.zw * 0.5;
  vec2 local = position - uRect.xy - halfSize;
  float radius = min(uRadius, min(halfSize.x, halfSize.y));
  float distance = boxDistance(local, halfSize, radius);
  vec2 normal = boxNormal(local, halfSize, radius);

  float edge = clamp(1.0 + distance / uDepth, 0.0, 1.0);
  float bend = 1.0 - sqrt(max(1.0 - edge * edge, 0.0));
  vec2 shift = -normal * bend * uRefraction;

  vec4 glass = frosted(position + shift);
  if (bend > 0.02) {
    glass.r = mix(glass.r, frosted(position + shift * (1.0 + uDispersion)).r, 0.8);
    glass.b = mix(glass.b, frosted(position + shift * (1.0 - uDispersion)).b, 0.8);
  }

  float luma = dot(glass.rgb, vec3(0.2126, 0.7152, 0.0722));
  vec3 color = clamp(mix(vec3(luma), glass.rgb, uSaturation), 0.0, 1.0);
  color = color * (1.0 - uTint.a) + uTint.rgb * uTint.a;
  float alpha = glass.a * (1.0 - uTint.a) + uTint.a;

  float facing = dot(normal, normalize(vec2(-0.6, -0.8)));
  float rim = smoothstep(0.82, 1.0, edge);
  float light = pow(abs(facing), 2.0) * (facing > 0.0 ? 1.0 : 0.55);
  color += (rim * light + bend * 0.06) * uRim * alpha;

  fragColor = vec4(clamp(color, 0.0, alpha), alpha);
}
