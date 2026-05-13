precision highp float;

varying vec2 v_uv;

uniform vec2  u_resolution;
uniform float u_time;

// Glyph params (uniforms — driven by tweakpane)
uniform float u_weight;       // stem/arm thickness
uniform float u_chamfer;      // corner chamfer size
uniform float u_armLen;       // overall width
uniform float u_height;       // overall height
uniform float u_midShrink;    // shorter middle arm (E, F, B-mid) — fraction 0..1
uniform float u_hollow;       // 0 = solid, >0 = double-line outline thickness
uniform float u_aa;           // anti-alias band width in pixels
uniform float u_diagThick;    // diagonal stroke thickness multiplier (K, Y, N)
uniform int   u_glyph;        // which glyph to render

// FX
uniform float u_chromAberr;
uniform float u_warp;

// =========== SDF primitives ===========

float sdBox(vec2 p, vec2 b) {
  vec2 d = abs(p) - b;
  return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

// Rectangle with 45° chamfered corners.
float sdChamferBox(vec2 p, vec2 b, float c) {
  float box = sdBox(p, b);
  vec2 q = abs(p);
  float diag = (q.x + q.y - (b.x + b.y) + c) * 0.7071067;
  return max(box, diag);
}

// Chamfer only the corners on a chosen side (sign masks).
// sx: +1 chamfers right side, -1 left, 0 both
// sy: same for vertical
float sdChamferBoxSide(vec2 p, vec2 b, float c, float sx, float sy) {
  float box = sdBox(p, b);
  // mask: 1 if on chamfered quadrant, 0 otherwise
  float mx = (sx == 0.0) ? 1.0 : step(0.0, p.x * sx);
  float my = (sy == 0.0) ? 1.0 : step(0.0, p.y * sy);
  float m = mx * my;
  vec2 q = abs(p);
  float diag = (q.x + q.y - (b.x + b.y) + c) * 0.7071067;
  return max(box, mix(-1.0, diag, m));
}

// Distance to line segment a→b.
float sdSegment(vec2 p, vec2 a, vec2 b) {
  vec2 pa = p - a, ba = b - a;
  float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
  return length(pa - ba * h);
}

// Rounded rectangle with per-corner radii.
// r = (top-right, bottom-right, top-left, bottom-left) — iquilez convention
float sdRoundedBox(vec2 p, vec2 b, vec4 r) {
  r.xy = (p.x > 0.0) ? r.xy : r.zw;
  r.x  = (p.y > 0.0) ? r.x  : r.y;
  vec2 q = abs(p) - b + r.x;
  return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r.x;
}

// =========== Glyphs ===========

// E — stem + 3 horizontal arms, middle one shorter.
float sdGlyphE(vec2 p) {
  float halfH = u_height * 0.5;
  float halfW = u_armLen * 0.5;
  float w = u_weight * 0.5;
  float c = u_chamfer;
  float stem = sdChamferBox(p - vec2(-halfW + w, 0.0), vec2(w, halfH), c);
  float top  = sdChamferBox(p - vec2(0.0,  halfH - w), vec2(halfW, w), c);
  float midHW = halfW * (1.0 - u_midShrink);
  float mid  = sdChamferBox(p - vec2(-halfW + midHW, 0.0), vec2(midHW, w), c);
  float bot  = sdChamferBox(p - vec2(0.0, -halfH + w), vec2(halfW, w), c);
  return min(min(stem, top), min(mid, bot));
}

// I — single vertical stem.
float sdGlyphI(vec2 p) {
  float w = u_weight * 0.5;
  return sdChamferBox(p, vec2(w, u_height * 0.5), u_chamfer);
}

// T — top bar + center stem.
float sdGlyphT(vec2 p) {
  float halfH = u_height * 0.5;
  float halfW = u_armLen * 0.5;
  float w = u_weight * 0.5;
  float c = u_chamfer;
  float top  = sdChamferBox(p - vec2(0.0,  halfH - w), vec2(halfW, w), c);
  float stem = sdChamferBox(p - vec2(0.0, -w), vec2(w, halfH - w), c);
  return min(top, stem);
}

// N — two vertical bars + diagonal.
float sdGlyphN(vec2 p) {
  float halfH = u_height * 0.5;
  float halfW = u_armLen * 0.5;
  float w = u_weight * 0.5;
  float c = u_chamfer;
  float left  = sdChamferBox(p - vec2(-halfW + w, 0.0), vec2(w, halfH), c);
  float right = sdChamferBox(p - vec2( halfW - w, 0.0), vec2(w, halfH), c);
  float diag  = sdSegment(p, vec2(-halfW + w, halfH - w),
                              vec2( halfW - w, -halfH + w)) - w * u_diagThick;
  return min(min(left, right), diag);
}

// K — stem + 2 diagonals meeting at the middle.
float sdGlyphK(vec2 p) {
  float halfH = u_height * 0.5;
  float halfW = u_armLen * 0.5;
  float w = u_weight * 0.5;
  float c = u_chamfer;
  float stem = sdChamferBox(p - vec2(-halfW + w, 0.0), vec2(w, halfH), c);
  vec2 joint = vec2(-halfW + 2.0 * w, 0.0);
  float up = sdSegment(p, joint, vec2(halfW,  halfH - w)) - w * u_diagThick;
  float dn = sdSegment(p, joint, vec2(halfW, -halfH + w)) - w * u_diagThick;
  return min(stem, min(up, dn));
}

// Y — V on top + stem going down from junction.
float sdGlyphY(vec2 p) {
  float halfH = u_height * 0.5;
  float halfW = u_armLen * 0.5;
  float w = u_weight * 0.5;
  float c = u_chamfer;
  float junctionY = halfH * 0.1;
  vec2 cnr = vec2(0.0, junctionY);
  float lU = sdSegment(p, vec2(-halfW, halfH), cnr) - w * u_diagThick;
  float rU = sdSegment(p, vec2( halfW, halfH), cnr) - w * u_diagThick;
  float stemHalfH = (junctionY + halfH) * 0.5;
  float stemCy    = (junctionY - halfH) * 0.5;
  float stem = sdChamferBox(p - vec2(0.0, stemCy), vec2(w, stemHalfH), c);
  return min(min(lU, rU), stem);
}

// S — stencil-style: 3 horizontal bars + 2 vertical connectors.
float sdGlyphS(vec2 p) {
  float halfH = u_height * 0.5;
  float halfW = u_armLen * 0.5;
  float w = u_weight * 0.5;
  float c = u_chamfer;
  float top = sdChamferBox(p - vec2(0.0,  halfH - w),     vec2(halfW, w), c);
  float mid = sdChamferBox(p,                              vec2(halfW, w), c);
  float bot = sdChamferBox(p - vec2(0.0, -halfH + w),     vec2(halfW, w), c);
  float lv = sdChamferBox(p - vec2(-halfW + w, halfH * 0.5), vec2(w, halfH * 0.5 - w), c);
  float rv = sdChamferBox(p - vec2( halfW - w,-halfH * 0.5), vec2(w, halfH * 0.5 - w), c);
  return min(min(min(top, mid), bot), min(lv, rv));
}

// U — two vertical sticks + bottom half-annulus.
// Sticks chamfer only their top corners so the bottom blends into the curve.
float sdGlyphU(vec2 p) {
  float halfH = u_height * 0.5;
  float halfW = u_armLen * 0.5;
  float w = u_weight * 0.5;
  float c = u_chamfer;

  float R  = halfW;
  float ri = max(halfW - 2.0 * w, 0.01);
  float cy = -halfH + R;

  // half-annulus, lower half
  vec2 rp = p - vec2(0.0, cy);
  float ring = max(length(rp) - R, ri - length(rp));
  ring = max(ring, rp.y);

  // Sticks: extend slightly into the curve area for clean overlap
  float overlap = w * 0.5;
  float stickTop    = halfH;
  float stickBottom = cy - overlap;
  float stickHalfH  = (stickTop - stickBottom) * 0.5;
  float stickCy     = (stickTop + stickBottom) * 0.5;

  float left  = sdChamferBoxSide(p - vec2(-halfW + w, stickCy),
                                 vec2(w, stickHalfH), c, 0.0, 1.0);
  float right = sdChamferBoxSide(p - vec2( halfW - w, stickCy),
                                 vec2(w, stickHalfH), c, 0.0, 1.0);

  return min(ring, min(left, right));
}

// D — left stem + rounded right side, with closed interior hole.
float sdGlyphD(vec2 p) {
  float halfH = u_height * 0.5;
  float halfW = u_armLen * 0.5;
  float w = u_weight * 0.5;
  float c = u_chamfer;

  // outer: right side rounded (radius capped), left corners chamfered
  float rOuter = min(halfW, halfH);
  float outer = sdRoundedBox(p, vec2(halfW, halfH),
                             vec4(rOuter, rOuter, 0.0, 0.0));
  vec2 q = vec2(max(-p.x, 0.0), abs(p.y));
  float diag = (q.x + q.y - (halfW + halfH) + c) * 0.7071067;
  outer = max(outer, diag);

  // inner cavity: shrunk by `w` from every outer wall except the left stem,
  // which carves out `2w` (so cavity sits right of the stem).
  float xMin = -halfW + 2.0 * w;
  float xMax =  halfW - w;
  float innerCx = (xMin + xMax) * 0.5;
  float innerHW = (xMax - xMin) * 0.5;
  float innerHH = halfH - w;
  float rInner  = min(innerHW, innerHH);
  float inner   = sdRoundedBox(p - vec2(innerCx, 0.0),
                               vec2(innerHW, innerHH),
                               vec4(rInner, rInner, 0.0, 0.0));
  return max(outer, -inner);
}

// B — D-construction stacked twice + shared left stem.
float sdGlyphB(vec2 p) {
  float halfH = u_height * 0.5;
  float halfW = u_armLen * 0.5;
  float w = u_weight * 0.5;
  float c = u_chamfer;
  float lobeH = halfH * 0.5;

  // top lobe (D-shape, half height) — offset up
  vec2 pt = p - vec2(0.0, lobeH);
  float outerT = sdRoundedBox(pt, vec2(halfW, lobeH), vec4(lobeH, lobeH, 0.0, 0.0));
  vec2 qt = vec2(max(-pt.x, 0.0), abs(pt.y));
  float diagT = (qt.x + qt.y - (halfW + lobeH) + c) * 0.7071067;
  outerT = max(outerT, diagT);
  float innerT = sdRoundedBox(pt, vec2(halfW - 2.0 * w, lobeH - w),
                              vec4(lobeH - w, lobeH - w, 0.0, 0.0));
  float top = max(outerT, -innerT);

  // bottom lobe
  vec2 pb = p - vec2(0.0, -lobeH);
  float outerB = sdRoundedBox(pb, vec2(halfW, lobeH), vec4(lobeH, lobeH, 0.0, 0.0));
  vec2 qb = vec2(max(-pb.x, 0.0), abs(pb.y));
  float diagB = (qb.x + qb.y - (halfW + lobeH) + c) * 0.7071067;
  outerB = max(outerB, diagB);
  float innerB = sdRoundedBox(pb, vec2(halfW - 2.0 * w, lobeH - w),
                              vec4(lobeH - w, lobeH - w, 0.0, 0.0));
  float bot = max(outerB, -innerB);

  return min(top, bot);
}

// =========== Glyph dispatcher ===========

float sdGlyph(vec2 p) {
  if (u_glyph == 0) return sdGlyphE(p);
  if (u_glyph == 1) return sdGlyphD(p);
  if (u_glyph == 2) return sdGlyphU(p);
  if (u_glyph == 3) return sdGlyphB(p);
  if (u_glyph == 4) return sdGlyphN(p);
  if (u_glyph == 5) return sdGlyphI(p);
  if (u_glyph == 6) return sdGlyphT(p);
  if (u_glyph == 7) return sdGlyphS(p);
  if (u_glyph == 8) return sdGlyphK(p);
  return sdGlyphY(p);
}

// =========== Effects ===========

vec2 applyWarp(vec2 p) {
  if (u_warp <= 0.0001) return p;
  float a = u_warp;
  p.x += sin(p.y * 8.0 + u_time * 1.2) * a;
  p.y += sin(p.x * 6.0 + u_time * 0.9) * a * 0.7;
  return p;
}

float sampleLogo(vec2 p) {
  float d = sdGlyph(p);
  if (u_hollow > 0.0001) return abs(d) - u_hollow;
  return d;
}

float fillMask(float d, float px) {
  return 1.0 - smoothstep(-u_aa * px, u_aa * px, d);
}

void main() {
  vec2 uv = (gl_FragCoord.xy - 0.5 * u_resolution) / min(u_resolution.x, u_resolution.y) * 2.0;
  float px = 2.0 / min(u_resolution.x, u_resolution.y);
  vec2 p = applyWarp(uv);

  vec3 col;
  if (u_chromAberr > 0.0001) {
    vec2 off = vec2(u_chromAberr, 0.0);
    float dR = sampleLogo(p + off);
    float dG = sampleLogo(p);
    float dB = sampleLogo(p - off);
    col = vec3(fillMask(dR, px), fillMask(dG, px), fillMask(dB, px));
    col = 1.0 - col;
  } else {
    float d = sampleLogo(p);
    col = vec3(1.0 - fillMask(d, px));
  }

  gl_FragColor = vec4(col, 1.0);
}
