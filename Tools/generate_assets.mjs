// Builds Cultra/Assets.xcassets flag imagesets from the vector PDFs,
// and derives a per-country color theme from each flag's real dominant colors.
import fs from 'fs';
import path from 'path';

const ROOT = '/Users/bradb/Coding/Cultra';
const manifest = JSON.parse(fs.readFileSync(`${ROOT}/Research/manifest.json`, 'utf8'));
const { palettes } = JSON.parse(fs.readFileSync(`${ROOT}/Research/flag_palettes.json`, 'utf8'));
const PDF_DIR = `${ROOT}/build/flags-pdf`;
const CAT = `${ROOT}/Etiqo/Assets.xcassets`;
const FLAGS = `${CAT}/Flags`;

fs.mkdirSync(FLAGS, { recursive: true });
fs.writeFileSync(`${CAT}/Contents.json`, JSON.stringify({ info: { author: 'xcode', version: 1 } }, null, 2));
fs.writeFileSync(`${FLAGS}/Contents.json`, JSON.stringify({ info: { author: 'xcode', version: 1 }, properties: { 'provides-namespace': true } }, null, 2));

// ---- color helpers -------------------------------------------------------
const hex2rgb = h => [parseInt(h.slice(1, 3), 16), parseInt(h.slice(3, 5), 16), parseInt(h.slice(5, 7), 16)];
const rgb2hex = ([r, g, b]) => '#' + [r, g, b].map(v => Math.max(0, Math.min(255, Math.round(v))).toString(16).padStart(2, '0')).join('').toUpperCase();

function rgb2hsl([r, g, b]) {
  r /= 255; g /= 255; b /= 255;
  const mx = Math.max(r, g, b), mn = Math.min(r, g, b), d = mx - mn;
  let h = 0;
  if (d) {
    if (mx === r) h = ((g - b) / d) % 6;
    else if (mx === g) h = (b - r) / d + 2;
    else h = (r - g) / d + 4;
    h *= 60; if (h < 0) h += 360;
  }
  const l = (mx + mn) / 2;
  const s = d === 0 ? 0 : d / (1 - Math.abs(2 * l - 1));
  return [h, s, l];
}
function hsl2rgb([h, s, l]) {
  const c = (1 - Math.abs(2 * l - 1)) * s, x = c * (1 - Math.abs(((h / 60) % 2) - 1)), m = l - c / 2;
  let rgb;
  if (h < 60) rgb = [c, x, 0]; else if (h < 120) rgb = [x, c, 0]; else if (h < 180) rgb = [0, c, x];
  else if (h < 240) rgb = [0, x, c]; else if (h < 300) rgb = [x, 0, c]; else rgb = [c, 0, x];
  return rgb.map(v => (v + m) * 255);
}
// WCAG relative luminance
function lum(hex) {
  const s = hex2rgb(hex).map(v => { v /= 255; return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); });
  return 0.2126 * s[0] + 0.7152 * s[1] + 0.0722 * s[2];
}
const contrast = (a, b) => { const [x, y] = [lum(a), lum(b)].sort((p, q) => q - p); return (x + 0.05) / (y + 0.05); };

/**
 * True colourfulness in absolute terms. HSL saturation explodes for near-black pixels
 * (a #0A0A14 black band reads as 33% saturated blue), so gate on raw channel spread instead.
 */
function chroma(hex) { const [r, g, b] = hex2rgb(hex); return Math.max(r, g, b) - Math.min(r, g, b); }
const isNeutral = hex => chroma(hex) < 30;

/** Adjust lightness until the color reads well as a saturated brand color on screen. */
function normalizeBrand(hex) {
  let [h, s, l] = rgb2hsl(hex2rgb(hex));
  if (isNeutral(hex) || s < 0.08) {
    // Achromatic band (e.g. Egypt's #000001 black) — HSL reports s=1.0 for it, so force it flat.
    l = Math.min(0.55, Math.max(0.32, l));
    return rgb2hex(hsl2rgb([h, 0, l]));
  }
  // Thin stripes anti-alias toward their neighbours in the raster, so give the hue a small
  // boost back toward the flag's intended vibrancy.
  s = Math.min(0.92, Math.max(0.45, s * 1.12));
  l = Math.min(0.58, Math.max(0.36, l));     // keeps white text legible on top
  return rgb2hex(hsl2rgb([h, s, l]));
}

function themeFor(id) {
  const sw = (palettes[id] || []).filter(s => s.fraction >= 0.02);
  if (!sw.length) return { primary: '#5A6B85', secondary: '#3D4A5E', accent: '#8A97AC' };
  // Favour large AND colourful areas: a mostly-white flag should still theme on its red disc,
  // and a black band must never be mistaken for a vivid hue.
  const scored = sw.map(s => {
    const [h] = rgb2hsl(hex2rgb(s.hex));
    const sat = isNeutral(s.hex) ? 0 : Math.min(1, chroma(s.hex) / 200);
    return { ...s, h, sat, score: s.fraction * (0.06 + 1.6 * sat) };
  }).sort((a, b) => b.score - a.score);

  const p = scored[0];
  const hueGap = (a, b) => { const d = Math.abs(a - b) % 360; return d > 180 ? 360 - d : d; };
  // Secondary: the next most significant colour that is visibly different in hue or lightness.
  let sec = scored.slice(1).find(c => hueGap(c.h, p.h) > 25 || Math.abs(rgb2hsl(hex2rgb(c.hex))[2] - rgb2hsl(hex2rgb(p.hex))[2]) > 0.25);
  const primary = normalizeBrand(p.hex);
  let secondary;
  if (sec) {
    secondary = normalizeBrand(sec.hex);
    // If the two ended up too close after normalisation, push the second one darker.
    if (contrast(primary, secondary) < 1.25) {
      const [h, s, l] = rgb2hsl(hex2rgb(secondary));
      secondary = rgb2hex(hsl2rgb([h, s, Math.max(0.2, l - 0.18)]));
    }
  } else {
    const [h, s, l] = rgb2hsl(hex2rgb(primary));
    secondary = rgb2hex(hsl2rgb([(h + 18) % 360, s, Math.max(0.18, l - 0.2)]));
  }
  const [ph, ps, pl] = rgb2hsl(hex2rgb(primary));
  const accent = rgb2hex(hsl2rgb([(ph + 24) % 360, Math.min(1, ps + 0.1), Math.min(0.7, pl + 0.16)]));
  const deep = rgb2hex(hsl2rgb([ph, Math.min(1, ps * 0.9), 0.14]));
  return {
    primary, secondary, accent, deep,
    onPrimary: contrast(primary, '#FFFFFF') >= 3.2 ? '#FFFFFF' : '#101319',
    swatches: sw.slice(0, 4).map(s => s.hex),
  };
}

// ---- build imagesets -----------------------------------------------------
let made = 0;
const themes = {};
for (const c of manifest) {
  const src = `${PDF_DIR}/${c.id}.pdf`;
  if (!fs.existsSync(src)) { console.error('MISSING PDF', c.id); continue; }
  const dir = `${FLAGS}/${c.id}.imageset`;
  fs.mkdirSync(dir, { recursive: true });
  fs.copyFileSync(src, `${dir}/${c.id}.pdf`);
  fs.writeFileSync(`${dir}/Contents.json`, JSON.stringify({
    images: [{ filename: `${c.id}.pdf`, idiom: 'universal' }],
    info: { author: 'xcode', version: 1 },
    properties: { 'preserves-vector-representation': true, 'template-rendering-intent': 'original' },
  }, null, 2));
  themes[c.id] = themeFor(c.id);
  made++;
}

fs.mkdirSync(`${ROOT}/Research`, { recursive: true });
fs.writeFileSync(`${ROOT}/Research/flag_themes.json`, JSON.stringify(themes, null, 2));

console.log(`imagesets: ${made}`);
const sample = ['jp', 'br', 'ch', 'us', 'za', 'in', 'ke', 'sa', 'fr', 'de'];
for (const s of sample) if (themes[s]) console.log(` ${s.padEnd(3)} primary ${themes[s].primary}  secondary ${themes[s].secondary}  accent ${themes[s].accent}  on ${themes[s].onPrimary}`);
