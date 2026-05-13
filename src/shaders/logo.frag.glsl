precision highp float;

varying vec2 v_uv;

uniform vec2  u_resolution;
uniform float u_time;

// Glyph params (uniforms — driven by tweakpane)
uniform float u_weight;       // stem/arm thickness
uniform float u_chamfer;      // corner chamfer size
uniform float u_armLen;       // arm length (right reach)
uniform float u_height;       // total height
uniform float u_midShrink;    // how much shorter the middle arm is (0..1)
uniform float u_hollow;       // 0 = solid, >0 = double-line outline thickness
uniform float u_aa;           // anti-alias band width in pixels

// FX uniforms
uniform float u_chromAberr;   // chromatic aberration strength
uniform float u_warp;         // sin-wave displacement amplitude

// =========== SDF primitives ===========

float sdBox(vec2 p, vec2 b) {
  vec2 d = abs(p) - b;
  return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

// Rectangle with 45° chamfered corners.
// b = half-extents, c = chamfer offset along each axis.
float sdChamferBox(vec2 p, vec2 b, float c) {
  float box = sdBox(p, b);
  vec2 q = abs(p);
  // each corner is clipped by the line x+y = bx+by - c
  // signed distance from that half-plane (positive outside):
  float diag = (q.x + q.y - (b.x + b.y) + c) * 0.7071067;
  return max(box, diag);
}

// =========== Glyph: E ===========
// Constructed as union of 4 chamfered boxes: stem + 3 arms.
float sdGlyphE(vec2 p) {
  float halfH = u_height * 0.5;
  float halfW = u_armLen * 0.5;
  float w     = u_weight * 0.5;
  float c     = u_chamfer;

  // left stem
  float stem = sdChamferBox(p - vec2(-halfW + w, 0.0), vec2(w, halfH), c);

  // top arm (extends from stem to the right)
  float armCx = -halfW + halfW;            // = 0
  float topArm = sdChamferBox(p - vec2(armCx, halfH - w), vec2(halfW, w), c);

  // middle arm (shorter)
  float midHalfW = halfW * (1.0 - u_midShrink);
  float midCx = -halfW + midHalfW;
  float midArm = sdChamferBox(p - vec2(midCx, 0.0), vec2(midHalfW, w), c);

  // bottom arm
  float botArm = sdChamferBox(p - vec2(armCx, -halfH + w), vec2(halfW, w), c);

  return min(min(stem, topArm), min(midArm, botArm));
}

// =========== Effects ===========

vec2 applyWarp(vec2 p) {
  if (u_warp <= 0.0001) return p;
  float a = u_warp;
  p.x += sin(p.y * 8.0 + u_time * 1.2) * a;
  p.y += sin(p.x * 6.0 + u_time * 0.9) * a * 0.7;
  return p;
}

// Sample the logo SDF — optionally with hollow outline.
float sampleLogo(vec2 p) {
  float d = sdGlyphE(p);
  if (u_hollow > 0.0001) {
    // double-line: |d| - hollow_radius
    return abs(d) - u_hollow;
  }
  return d;
}

float fillMask(float d, float px) {
  // smooth across one pixel band
  return 1.0 - smoothstep(-u_aa * px, u_aa * px, d);
}

void main() {
  // Center coords, square-ish space ranging roughly [-1, 1]
  vec2 uv = (gl_FragCoord.xy - 0.5 * u_resolution) / min(u_resolution.x, u_resolution.y) * 2.0;

  // pixel size in our coord space
  float px = 2.0 / min(u_resolution.x, u_resolution.y);

  vec2 p = applyWarp(uv);

  vec3 col;
  if (u_chromAberr > 0.0001) {
    vec2 off = vec2(u_chromAberr, 0.0);
    float dR = sampleLogo(p + off);
    float dG = sampleLogo(p);
    float dB = sampleLogo(p - off);
    col = vec3(fillMask(dR, px), fillMask(dG, px), fillMask(dB, px));
    // ink = dark on light: invert
    col = 1.0 - col;
  } else {
    float d = sampleLogo(p);
    float m = fillMask(d, px);
    col = vec3(1.0 - m);
  }

  // paper tone
  vec3 paper = vec3(0.945, 0.945, 0.93);
  col = mix(paper, col, step(0.001, 1.0 - col.r * col.g * col.b) * 0.0 + 1.0);

  gl_FragColor = vec4(col, 1.0);
}
