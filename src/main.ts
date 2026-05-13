import createRegl from 'regl';
import { Pane } from 'tweakpane';

import vertSrc from './shaders/quad.vert.glsl?raw';
import fragSrc from './shaders/logo.frag.glsl?raw';
import {
  defaults,
  GLYPHS,
  MODES,
  glyphIndex,
  modeIndex,
  type Params,
} from './core/params';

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

const params: Params = { ...defaults };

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

    u_mode: () => modeIndex(params.mode),
    u_glyph: () => glyphIndex(params.glyph),

    u_weight: () => params.weight,
    u_chamfer: () => params.chamfer,
    u_armLen: () => params.armLen,
    u_height: () => params.height,
    u_midShrink: () => params.midShrink,
    u_diagThick: () => params.diagThick,

    u_periphScale: () => params.periphScale,
    u_centerScale: () => params.centerScale,
    u_gridStep: () => params.gridStep,
    u_centerSep: () => params.centerSep,

    u_hollow: () => params.hollow,
    u_aa: () => params.aa,
    u_chromAberr: () => params.chromAberr,
    u_warp: () => params.warp,
  },
});

// ---------- tweakpane ----------
const pane = new Pane({ container: document.getElementById('tp')! });

pane.addBinding(params, 'mode', {
  options: Object.fromEntries(MODES.map((m) => [m, m])),
});
pane.addBinding(params, 'glyph', {
  options: Object.fromEntries(GLYPHS.map((g) => [g, g])),
});

const fGlyph = pane.addFolder({ title: 'glyph shape' });
fGlyph.addBinding(params, 'weight',    { min: 0.05, max: 0.6,  step: 0.005 });
fGlyph.addBinding(params, 'chamfer',   { min: 0.0,  max: 0.15, step: 0.002 });
fGlyph.addBinding(params, 'armLen',    { min: 0.2,  max: 1.4,  step: 0.01 });
fGlyph.addBinding(params, 'height',    { min: 0.4,  max: 1.6,  step: 0.01 });
fGlyph.addBinding(params, 'midShrink', { min: 0.0,  max: 0.5,  step: 0.01 });
fGlyph.addBinding(params, 'diagThick', { min: 0.4,  max: 1.6,  step: 0.05 });

const fMon = pane.addFolder({ title: 'monogram layout' });
fMon.addBinding(params, 'periphScale', { min: 0.10, max: 0.80, step: 0.01 });
fMon.addBinding(params, 'centerScale', { min: 0.40, max: 1.50, step: 0.01 });
fMon.addBinding(params, 'gridStep',    { min: 0.20, max: 0.90, step: 0.01 });
fMon.addBinding(params, 'centerSep',   { min: 0.00, max: 0.60, step: 0.01 });

const fRen = pane.addFolder({ title: 'rendering' });
fRen.addBinding(params, 'hollow', { min: 0.0, max: 0.05, step: 0.001 });
fRen.addBinding(params, 'aa',     { min: 0.3, max: 3.0,  step: 0.1   });

const fFx = pane.addFolder({ title: 'effects' });
fFx.addBinding(params, 'chromAberr', { min: 0.0, max: 0.04, step: 0.0005 });
fFx.addBinding(params, 'warp',       { min: 0.0, max: 0.08, step: 0.001  });

// expose for screenshot/E2E tooling
(window as unknown as { __ml: unknown }).__ml = { params, GLYPHS, MODES };

// ---------- loop ----------
regl.frame(() => {
  regl.clear({ color: [0.945, 0.945, 0.93, 1] });
  draw();
});
