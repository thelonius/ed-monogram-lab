// Shared parameter bag. Bound to tweakpane in main.ts, read each frame in the
// render loop, pushed as uniforms into the shader.
//
// As the framework grows, each Effect plugin will declare its own slice here.
export interface Params {
  // glyph
  weight: number;
  chamfer: number;
  armLen: number;
  height: number;
  midShrink: number;
  hollow: number;
  aa: number;
  // effects
  chromAberr: number;
  warp: number;
}

export const defaults: Params = {
  weight: 0.32,
  chamfer: 0.04,
  armLen: 0.95,
  height: 1.10,
  midShrink: 0.18,
  hollow: 0.0,
  aa: 1.0,
  chromAberr: 0.0,
  warp: 0.0,
};
