// Shared parameter bag. Bound to tweakpane in main.ts, read each frame in the
// render loop, pushed as uniforms into the shader.
//
// As the framework grows, each Effect plugin will declare its own slice here.
export const GLYPHS = ['E', 'D', 'U', 'B', 'N', 'I', 'T', 'S', 'K', 'Y'] as const;
export type GlyphName = typeof GLYPHS[number];

export const MODES = ['single', 'monogram'] as const;
export type Mode = typeof MODES[number];

export const ANIMS = ['off', 'breath', 'rumble', 'pulse'] as const;
export type Anim = typeof ANIMS[number];

export interface Params {
  mode: Mode;
  glyph: GlyphName;

  // base glyph shape (used directly in single mode; scaled in monogram mode)
  weight: number;
  chamfer: number;
  armLen: number;
  height: number;
  midShrink: number;
  diagThick: number;

  // monogram layout
  periphScale: number;
  centerScale: number;
  gridStep: number;
  centerSep: number;

  // rendering
  hollow: number;
  aa: number;

  // effects
  chromAberr: number;
  warp: number;

  // animation
  anim: Anim;
  animSpeed: number;
}

export const defaults: Params = {
  mode: 'monogram',
  glyph: 'E',

  weight: 0.32,
  chamfer: 0.04,
  armLen: 0.95,
  height: 1.10,
  midShrink: 0.18,
  diagThick: 0.9,

  periphScale: 0.22,
  centerScale: 0.65,
  gridStep: 0.70,
  centerSep: 0.32,

  hollow: 0.0,
  aa: 1.0,

  chromAberr: 0.0,
  warp: 0.0,

  anim: 'off',
  animSpeed: 1.0,
};

export function glyphIndex(name: GlyphName): number {
  return GLYPHS.indexOf(name);
}

export function modeIndex(name: Mode): number {
  return MODES.indexOf(name);
}
