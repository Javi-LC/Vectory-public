#include <flutter/runtime_effect.glsl>
uniform vec2 uTextureOrigin;
uniform vec2 uTextureExtent;
uniform vec2 uCenter;
uniform vec2 uHalfSize;
uniform float uRadius;
uniform float uRefraction;
uniform float uThickness;
uniform float uReflection;
uniform vec4 uTint;
uniform vec2 uLight;
uniform vec4 uPathBounds;
uniform float uPathSigma;
uniform float uOpacity;
uniform sampler2D uSharp;
uniform sampler2D uBlurred;
uniform sampler2D uSurface;
out vec4 fragColor;

// Inverse of the Gaussian half-plane coverage. Curves/thin stems are an
// optical approximation; the actual vector path still clips the output.
float pathDepth(vec2 uv) {
  float v = clamp(texture(uSurface, uv).a * 2.0 - 1.0, -0.9998, 0.9998);
  float l = log(1.0 - v * v);
  float a = 2.0 / (3.14159265 * 0.147) + l * 0.5;
  return sign(v) * sqrt(max(0.0, sqrt(max(0.0, a*a-l/0.147))-a)) * 1.41421356 * uPathSigma;
}

void main() {
  vec2 position = FlutterFragCoord().xy;
  vec2 p = position - uCenter;
  vec2 q = abs(p) - uHalfSize + vec2(uRadius);
  vec2 corner = max(q, vec2(0.0));
  float distance = length(corner) + min(max(q.x, q.y), 0.0) - uRadius;
  vec2 normal;
  if (length(corner) > 0.0001) {
    normal = normalize(corner) * sign(p);
  } else if (q.x > q.y) {
    normal = vec2(sign(p.x), 0.0);
  } else {
    normal = vec2(0.0, sign(p.y));
  }
  if (uPathSigma > 0.0) {
    vec2 extent = uPathBounds.zw;
    vec2 uvShape = (position - uPathBounds.xy) / extent;
    vec2 stepX = vec2(1.0 / extent.x, 0.0);
    vec2 stepY = vec2(0.0, 1.0 / extent.y);
    vec2 gradient = vec2(
      texture(uSurface, uvShape + stepX).a - texture(uSurface, uvShape - stepX).a,
      texture(uSurface, uvShape + stepY).a - texture(uSurface, uvShape - stepY).a);
    normal = -gradient / max(length(gradient), 0.0001);
    distance = -pathDepth(uvShape);
  }
  float depth = max(0.0, -distance);
  float band = max(1.0, min(uThickness, min(uHalfSize.x, uHalfSize.y)));
  float phase = clamp(depth / band, 0.0, 1.0);
  // Bounded lensing, continuous at both sides of the bevel.
  vec2 refracted = position - normal * (sin(phase * 3.14159265) * uRefraction);
  vec2 uv = (refracted - uTextureOrigin) / uTextureExtent;
  vec4 sharp = texture(uSharp, uv);
  vec4 soft = texture(uBlurred, uv);
  float edge = exp(-depth / max(1.0, band * 0.32));
  vec4 substrate = mix(soft, sharp, edge * 0.78);
  // Texture colors are premultiplied. Tint uses srcOver, preserving empty alpha.
  vec4 colored = vec4(uTint.rgb * uTint.a, uTint.a) + substrate * (1.0 - uTint.a);
  float facing = dot(normal, normalize(uLight));
  float narrow = exp(-depth / 1.15);
  float broad = exp(-depth / max(1.0, band * 0.55));
  float highlight = uReflection * (
      narrow * (0.12 + 0.70 * pow(max(facing, 0.0), 3.0)) +
      broad * 0.12 * pow(max(facing, 0.0), 2.0));
  float shade = uReflection * broad * max(-facing, 0.0) * 0.09;
  colored.rgb *= 1.0 - shade;
  vec4 material = vec4(vec3(highlight), highlight) + colored * (1.0 - highlight);
  vec2 originalUV = (position - uTextureOrigin) / uTextureExtent;
  fragColor = mix(texture(uSharp, originalUV), material, uOpacity);
}
