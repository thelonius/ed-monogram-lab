# ed-monogram-lab

Лаборатория для анимаций и шейдерных этюдов вокруг моего монограммного знака `ED / DUBNITSKY`.

## Идея

Знак воссоздаётся **процедурно в фрагментном шейдере** как signed distance field. Каждая буква — отдельная GLSL-функция `float sdGlyphX(vec2 p)`, принимающая параметры (толщина, фаска, разрывы, пропорции). Логотип целиком — `min()` от всех букв с трансформациями.

Это даёт три приятных свойства:
- бесконечный зум без потери качества — никакой растеризации;
- параметры — обычные `uniform`, можно анимировать чем угодно (таймлайн / scroll / mic / midi);
- эффекты применяются как preprocessing координаты перед сэмплом SDF (волна = `p += sin(...)` до вызова `sdGlyph`), либо постпроцесс по `d` (контур = `abs(d) - r`, glow = `exp(-d^2)`).

Морфинг между буквами и состояниями — `mix(sdA, sdB, t)`.

## Стек

- **Vite + TypeScript** — сборка
- **regl** — WebGL-хелперы (≈30 kb)
- **tweakpane** — GUI для всех параметров

Никакого Three.js: вся геометрия — один fullscreen triangle, всё остальное в шейдере.

## Структура

```
src/
  main.ts                 — точка входа, цикл, биндинг tweakpane → uniforms
  core/
    params.ts             — типизированный bag параметров с дефолтами
    glyphs/               — (будет) по файлу на букву
  shaders/
    quad.vert.glsl        — fullscreen triangle
    logo.frag.glsl        — SDF-примитивы + sdGlyphE + эффекты
  effects/                — (будет) плагины эффектов
public/
  logo_reference.svg      — оригинал, извлечённый из .ai-файла
```

## Запуск

```bash
npm install
npm run dev
```

## Что сейчас работает

- **10 параметрических глифов** в одном fragment-шейдере: E, D, U, B, N, I, T, S, K, Y. Каждый — функция `float sdGlyphX(vec2 p, GP gp)`, принимающая `GP` (struct из weight/chamfer/armLen/height/midShrink/diagThick). Глифы построены из общих SDF-примитивов: `sdChamferBox`, `sdRoundedBox`, `sdSegment`.
- **Композиция монограммы** (`u_mode = monogram`): 9 периферийных букв на 3×3-решётке (D-U-B / N-I-T / S-K-Y) + большие центральные E и D, наложенные сверху. Параметрами `periphScale`, `centerScale`, `gridStep`, `centerSep` регулируется относительный размер и геометрия.
- **Hollow-режим** (`abs(d) - r`): на ≈0.012 даёт двойной контур близко к оригиналу `.ai`.
- **4 встроенные анимации** (`anim` switch): `off`, `breath` (медленный цикл hollow), `rumble` (warp + chromatic aberration jitter), `pulse` (дыхание толщины штриха). Архитектура: `userParams` — что в UI; `liveParams` — что рендерится, считается каждый кадр как `userParams + animator(t)`.

## План

- [ ] Stencil-разрывы как параметр (как в оригинале — где буквы интересно режут друг друга)
- [ ] Effect-плагины как модули (вытащить chromAberr/warp + добавить pixel mosaic, slice glitch, gradient flow, particle emit)
- [ ] Параллакс между слоями (периметр / центральные двигаются независимо от курсора)
- [ ] Морфинг между глифами через `mix(sdA, sdB, t)`
- [ ] Аудио-реактив (FFT → params)
- [ ] Offline-рендер в видео через ffmpeg + headless canvas
