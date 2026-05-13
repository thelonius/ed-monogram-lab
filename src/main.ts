import createRegl from 'regl';
import { Pane } from 'tweakpane';

import vertSrc from './shaders/quad.vert.glsl?raw';
import fragSrc from './shaders/logo.frag.glsl?raw';
import {
  defaults,
  GLYPHS,
  MODES,
  ANIMS,
  glyphIndex,
  modeIndex,
  type Params,
} from './core/params';
import { applyAnim } from './core/anim';

const canvas = document.getElementById('stage') as HTMLCanvasElement;

function fitCanvas() {
  const dpr = Math.min(window.devicePixelRatio || 1, 2);
  const size = Math.min(window.innerWidth, window.innerHeight) - 40;
  canvas.style.width = `${size}px`;
  canvas.style.height = `${size}px`;
  canvas.width = Math.floor(size * dpr);
  canvas.height = Math.floor(size * dpr);
}
fitCanvas();
window.addEventListener('resize', fitCanvas);

const regl = createRegl({
  canvas,
  attributes: { antialias: false, preserveDrawingBuffer: true },
});

// userParams: source of truth, edited by tweakpane.
// liveParams: what the renderer reads each frame; userParams + animation delta.
const userParams: Params = { ...defaults };
const liveParams: Params = { ...defaults };

const draw = regl({
  vert: vertSrc,
  frag: fragSrc,
  depth: { enable: false },
  attributes: {
    a_pos: [-1, -1, 3, -1, -1, 3],
  },
  count: 3,
  uniforms: {
    u_resolution: () => [canvas.width, canvas.height] as [number, number],
    u_time: ({ time }) => time,

    u_mode: () => modeIndex(liveParams.mode),
    u_glyph: () => glyphIndex(liveParams.glyph),

    u_weight: () => liveParams.weight,
    u_chamfer: () => liveParams.chamfer,
    u_armLen: () => liveParams.armLen,
    u_height: () => liveParams.height,
    u_midShrink: () => liveParams.midShrink,
    u_diagThick: () => liveParams.diagThick,

    u_periphScale: () => liveParams.periphScale,
    u_centerScale: () => liveParams.centerScale,
    u_gridStep: () => liveParams.gridStep,
    u_centerSep: () => liveParams.centerSep,

    u_hollow: () => liveParams.hollow,
    u_aa: () => liveParams.aa,
    u_chromAberr: () => liveParams.chromAberr,
    u_warp: () => liveParams.warp,
  },
});

// ---------- tweakpane ----------
const pane = new Pane({ container: document.getElementById('tp')! });

pane.addBinding(userParams, 'mode', {
  options: Object.fromEntries(MODES.map((m) => [m, m])),
});
pane.addBinding(userParams, 'glyph', {
  options: Object.fromEntries(GLYPHS.map((g) => [g, g])),
});

const fGlyph = pane.addFolder({ title: 'glyph shape' });
fGlyph.addBinding(userParams, 'weight',    { min: 0.05, max: 0.6,  step: 0.005 });
fGlyph.addBinding(userParams, 'chamfer',   { min: 0.0,  max: 0.15, step: 0.002 });
fGlyph.addBinding(userParams, 'armLen',    { min: 0.2,  max: 1.4,  step: 0.01 });
fGlyph.addBinding(userParams, 'height',    { min: 0.4,  max: 1.6,  step: 0.01 });
fGlyph.addBinding(userParams, 'midShrink', { min: 0.0,  max: 0.5,  step: 0.01 });
fGlyph.addBinding(userParams, 'diagThick', { min: 0.4,  max: 1.6,  step: 0.05 });

const fMon = pane.addFolder({ title: 'monogram layout' });
fMon.addBinding(userParams, 'periphScale', { min: 0.10, max: 0.80, step: 0.01 });
fMon.addBinding(userParams, 'centerScale', { min: 0.40, max: 1.50, step: 0.01 });
fMon.addBinding(userParams, 'gridStep',    { min: 0.20, max: 0.90, step: 0.01 });
fMon.addBinding(userParams, 'centerSep',   { min: 0.00, max: 0.60, step: 0.01 });

const fRen = pane.addFolder({ title: 'rendering' });
fRen.addBinding(userParams, 'hollow', { min: 0.0, max: 0.05, step: 0.001 });
fRen.addBinding(userParams, 'aa',     { min: 0.3, max: 3.0,  step: 0.1   });

const fFx = pane.addFolder({ title: 'effects' });
fFx.addBinding(userParams, 'chromAberr', { min: 0.0, max: 0.04, step: 0.0005 });
fFx.addBinding(userParams, 'warp',       { min: 0.0, max: 0.08, step: 0.001  });

const fAnim = pane.addFolder({ title: 'animation' });
fAnim.addBinding(userParams, 'anim', {
  options: Object.fromEntries(ANIMS.map((a) => [a, a])),
});
fAnim.addBinding(userParams, 'animSpeed', { min: 0.1, max: 4.0, step: 0.05 });

// debug hook for E2E tooling
(window as unknown as { __ml: unknown }).__ml = {
  userParams,
  liveParams,
  GLYPHS,
  MODES,
  ANIMS,
};

// ---------- loop ----------
regl.frame(({ time }) => {
  // start from user-set base each frame, then layer animation on top
  Object.assign(liveParams, userParams);
  if (userParams.anim !== 'off') {
    applyAnim(userParams.anim, time * userParams.animSpeed, liveParams, userParams);
  }

  regl.clear({ color: [0.945, 0.945, 0.93, 1] });
  draw();
});
