precision highp float;

varying vec2 v_uv;

uniform vec2  u_resolution;
uniform float u_time;

// Glyph shape — base (used when u_mode == 0 for single-glyph picker;
// scaled separately for periphery and centre in monogram mode).
uniform float u_weight;
uniform float u_chamfer;
uniform float u_armLen;
uniform float u_height;
uniform float u_midShrink;
uniform float u_diagThick;

// Mode
uniform int   u_mode;     // 0 = single glyph, 1 = full monogram
uniform int   u_glyph;    // which glyph for single mode

// Monogram-specific
uniform float u_periphScale;   // overall scale for periphery letters
uniform float u_centerScale;   // overall scale for central E/D
uniform float u_gridStep;      // distance from origin to corner cells
uniform float u_centerSep;     // horizontal offset of central E/D from origin

// Rendering
uniform float u_hollow;
uniform float u_aa;

// FX
uniform float u_chromAberr;
uniform float u_warp;

// =========== SDF primitives ===========

float sdBox(vec2 p, vec2 b) {
  vec2 d = abs(p) - b;
  return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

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
  float mx = (sx == 0.0) ? 1.0 : step(0.0, p.x * sx);
  float my = (sy == 0.0) ? 1.0 : step(0.0, p.y * sy);
  float m = mx * my;
  vec2 q = abs(p);
  float diag = (q.x + q.y - (b.x + b.y) + c) * 0.7071067;
  return max(box, mix(-1.0, diag, m));
}

float sdSegment(vec2 p, vec2 a, vec2 b) {
  vec2 pa = p - a, ba = b - a;
  float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
  return length(pa - ba * h);
}

float sdRoundedBox(vec2 p, vec2 b, vec4 r) {
  r.xy = (p.x > 0.0) ? r.xy : r.zw;
  r.x  = (p.y > 0.0) ? r.x  : r.y;
  vec2 q = abs(p) - b + r.x;
  return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r.x;
}

// =========== Glyph params struct ===========

struct GP {
  float w;    // weight (full stroke thickness)
  float c;    // corner chamfer
  float aL;   // arm length (overall width)
  float h;    // overall height
  float ms;   // mid-arm shrink (E)
  float dt;   // diagonal thickness multiplier (K, Y, N)
};

// =========== Glyphs ===========

float sdGlyphE(vec2 p, GP gp) {
  float halfH = gp.h * 0.5;
  float halfW = gp.aL * 0.5;
  float w = gp.w * 0.5;
  float c = gp.c;
  float stem = sdChamferBox(p - vec2(-halfW + w, 0.0), vec2(w, halfH), c);
  float top  = sdChamferBox(p - vec2(0.0,  halfH - w), vec2(halfW, w), c);
  float midHW = halfW * (1.0 - gp.ms);
  float mid  = sdChamferBox(p - vec2(-halfW + midHW, 0.0), vec2(midHW, w), c);
  float bot  = sdChamferBox(p - vec2(0.0, -halfH + w), vec2(halfW, w), c);
  return min(min(stem, top), min(mid, bot));
}

float sdGlyphI(vec2 p, GP gp) {
  float w = gp.w * 0.5;
  return sdChamferBox(p, vec2(w, gp.h * 0.5), gp.c);
}

float sdGlyphT(vec2 p, GP gp) {
  float halfH = gp.h * 0.5;
  float halfW = gp.aL * 0.5;
  float w = gp.w * 0.5;
  float c = gp.c;
  float top  = sdChamferBox(p - vec2(0.0,  halfH - w), vec2(halfW, w), c);
  float stem = sdChamferBox(p - vec2(0.0, -w), vec2(w, halfH - w), c);
  return min(top, stem);
}

float sdGlyphN(vec2 p, GP gp) {
  float halfH = gp.h * 0.5;
  float halfW = gp.aL * 0.5;
  float w = gp.w * 0.5;
  float c = gp.c;
  float left  = sdChamferBox(p - vec2(-halfW + w, 0.0), vec2(w, halfH), c);
  float right = sdChamferBox(p - vec2( halfW - w, 0.0), vec2(w, halfH), c);
  float diag  = sdSegment(p, vec2(-halfW + w, halfH - w),
                              vec2( halfW - w, -halfH + w)) - w * gp.dt;
  return min(min(left, right), diag);
}

float sdGlyphK(vec2 p, GP gp) {
  float halfH = gp.h * 0.5;
  float halfW = gp.aL * 0.5;
  float w = gp.w * 0.5;
  float c = gp.c;
  float stem = sdChamferBox(p - vec2(-halfW + w, 0.0), vec2(w, halfH), c);
  vec2 joint = vec2(-halfW + 2.0 * w, 0.0);
  float up = sdSegment(p, joint, vec2(halfW,  halfH - w)) - w * gp.dt;
  float dn = sdSegment(p, joint, vec2(halfW, -halfH + w)) - w * gp.dt;
  return min(stem, min(up, dn));
}

float sdGlyphY(vec2 p, GP gp) {
  float halfH = gp.h * 0.5;
  float halfW = gp.aL * 0.5;
  float w = gp.w * 0.5;
  float c = gp.c;
  float junctionY = halfH * 0.1;
  vec2 cnr = vec2(0.0, junctionY);
  float lU = sdSegment(p, vec2(-halfW, halfH), cnr) - w * gp.dt;
  float rU = sdSegment(p, vec2( halfW, halfH), cnr) - w * gp.dt;
  float stemHalfH = (junctionY + halfH) * 0.5;
  float stemCy    = (junctionY - halfH) * 0.5;
  float stem = sdChamferBox(p - vec2(0.0, stemCy), vec2(w, stemHalfH), c);
  return min(min(lU, rU), stem);
}

float sdGlyphS(vec2 p, GP gp) {
  float halfH = gp.h * 0.5;
  float halfW = gp.aL * 0.5;
  float w = gp.w * 0.5;
  float c = gp.c;
  float top = sdChamferBox(p - vec2(0.0,  halfH - w),     vec2(halfW, w), c);
  float mid = sdChamferBox(p,                              vec2(halfW, w), c);
  float bot = sdChamferBox(p - vec2(0.0, -halfH + w),     vec2(halfW, w), c);
  float lv = sdChamferBox(p - vec2(-halfW + w, halfH * 0.5), vec2(w, halfH * 0.5 - w), c);
  float rv = sdChamferBox(p - vec2( halfW - w,-halfH * 0.5), vec2(w, halfH * 0.5 - w), c);
  return min(min(min(top, mid), bot), min(lv, rv));
}

float sdGlyphU(vec2 p, GP gp) {
  float halfH = gp.h * 0.5;
  float halfW = gp.aL * 0.5;
  float w = gp.w * 0.5;
  float c = gp.c;

  float R  = halfW;
  float ri = max(halfW - 2.0 * w, 0.01);
  float cy = -halfH + R;

  vec2 rp = p - vec2(0.0, cy);
  float ring = max(length(rp) - R, ri - length(rp));
  ring = max(ring, rp.y);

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

float sdGlyphD(vec2 p, GP gp) {
  float halfH = gp.h * 0.5;
  float halfW = gp.aL * 0.5;
  float w = gp.w * 0.5;
  float c = gp.c;

  float rOuter = min(halfW, halfH);
  float outer = sdRoundedBox(p, vec2(halfW, halfH),
                             vec4(rOuter, rOuter, 0.0, 0.0));
  vec2 q = vec2(max(-p.x, 0.0), abs(p.y));
  float diag = (q.x + q.y - (halfW + halfH) + c) * 0.7071067;
  outer = max(outer, diag);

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

float sdGlyphB(vec2 p, GP gp) {
  float halfH = gp.h * 0.5;
  float halfW = gp.aL * 0.5;
  float w = gp.w * 0.5;
  float c = gp.c;
  float lobeH = halfH * 0.5;

  vec2 pt = p - vec2(0.0, lobeH);
  float outerT = sdRoundedBox(pt, vec2(halfW, lobeH), vec4(lobeH, lobeH, 0.0, 0.0));
  vec2 qt = vec2(max(-pt.x, 0.0), abs(pt.y));
  float diagT = (qt.x + qt.y - (halfW + lobeH) + c) * 0.7071067;
  outerT = max(outerT, diagT);
  float innerT = sdRoundedBox(pt, vec2(halfW - 2.0 * w, lobeH - w),
                              vec4(lobeH - w, lobeH - w, 0.0, 0.0));
  float top = max(outerT, -innerT);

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

// =========== Helpers ===========

GP baseGP() {
  return GP(u_weight, u_chamfer, u_armLen, u_height, u_midShrink, u_diagThick);
}

GP scaleGP(GP gp, float s) {
  return GP(gp.w * s, gp.c * s, gp.aL * s, gp.h * s, gp.ms, gp.dt);
}

float sdSingleGlyph(vec2 p) {
  GP gp = baseGP();
  if (u_glyph == 0) return sdGlyphE(p, gp);
  if (u_glyph == 1) return sdGlyphD(p, gp);
  if (u_glyph == 2) return sdGlyphU(p, gp);
  if (u_glyph == 3) return sdGlyphB(p, gp);
  if (u_glyph == 4) return sdGlyphN(p, gp);
  if (u_glyph == 5) return sdGlyphI(p, gp);
  if (u_glyph == 6) return sdGlyphT(p, gp);
  if (u_glyph == 7) return sdGlyphS(p, gp);
  if (u_glyph == 8) return sdGlyphK(p, gp);
  return sdGlyphY(p, gp);
}

// =========== Monogram composition ===========
//
//   D  U  B
//   N  I  T      <- I sits hidden behind big E and D
//   S  K  Y
//
// + central big E (left of origin) and D (right of origin), spanning two rows.

float sdMonogram(vec2 p) {
  GP base = baseGP();
  GP gpP = scaleGP(base, u_periphScale);
  GP gpC = scaleGP(base, u_centerScale);
  float s = u_gridStep;

  float d = 1e9;
  // periphery (3x3)
  d = min(d, sdGlyphD(p - vec2(-s,  s), gpP));
  d = min(d, sdGlyphU(p - vec2(0.0, s), gpP));
  d = min(d, sdGlyphB(p - vec2( s,  s), gpP));
  d = min(d, sdGlyphN(p - vec2(-s,  0.0), gpP));
  d = min(d, sdGlyphI(p - vec2(0.0, 0.0), gpP));
  d = min(d, sdGlyphT(p - vec2( s,  0.0), gpP));
  d = min(d, sdGlyphS(p - vec2(-s, -s), gpP));
  d = min(d, sdGlyphK(p - vec2(0.0, -s), gpP));
  d = min(d, sdGlyphY(p - vec2( s, -s), gpP));

  // big centrals
  d = min(d, sdGlyphE(p - vec2(-u_centerSep, 0.0), gpC));
  d = min(d, sdGlyphD(p - vec2( u_centerSep, 0.0), gpC));

  return d;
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
  float d = (u_mode == 1) ? sdMonogram(p) : sdSingleGlyph(p);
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
