// Animation channels mutate a Params object based on time `t` (seconds).
// Each animator is a pure function: (t) → partial params delta. The render
// loop merges that delta into `liveParams` on top of the user's `userParams`.
//
// Keep animators short and named — they're the canvas, not the frame.
import type { Anim, Params } from './params';

type Channels = Partial<Params>;

const TAU = Math.PI * 2;

function breath(t: number): Channels {
  // hollow oscillates 0 → 0.016 → 0; logo "inhales" between solid and outline
  return {
    hollow: 0.008 + 0.008 * Math.sin(t * 0.6 * TAU * 0.25),
  };
}

function rumble(t: number): Channels {
  // glitchy: warp + chromatic aberration jitter independently
  return {
    warp: 0.004 + 0.004 * Math.sin(t * 2.3),
    chromAberr: 0.002 + 0.002 * Math.abs(Math.sin(t * 1.7 + 0.5)),
  };
}

function pulse(t: number, base: Params): Channels {
  // proportional breathing of stroke weight + periphery scale
  const k = Math.sin(t * 0.35 * TAU);
  return {
    weight: base.weight + 0.04 * k,
    periphScale: base.periphScale + 0.012 * k,
  };
}

export function applyAnim(anim: Anim, t: number, live: Params, base: Params): void {
  // First reset animation-controlled channels to their base values, so
  // switching animations doesn't leave stale offsets.
  live.hollow      = base.hollow;
  live.warp        = base.warp;
  live.chromAberr  = base.chromAberr;
  live.weight      = base.weight;
  live.periphScale = base.periphScale;

  let delta: Channels;
  if (anim === 'breath')      delta = breath(t);
  else if (anim === 'rumble') delta = rumble(t);
  else if (anim === 'pulse')  delta = pulse(t, base);
  else                        return;

  Object.assign(live, delta);
}
