import { readFileSync, writeFileSync, mkdirSync, copyFileSync, readdirSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const t = JSON.parse(readFileSync(resolve(root, 'design/tokens.json'), 'utf8'));

const kebab = (s) => s.replace(/[A-Z]/g, (m) => '-' + m.toLowerCase());
const rgb = (hex) => {
  const h = hex.replace('#', '');
  return [0, 2, 4].map((i) => parseInt(h.slice(i, i + 2), 16));
};

let css = ':root {\n';
for (const [k, v] of Object.entries(t.color)) css += `  --c-${kebab(k)}: ${rgb(v).join(' ')};\n`;
for (const [k, v] of Object.entries(t.radius)) css += `  --r-${k}: ${v}px;\n`;
t.space.forEach((v, i) => (css += `  --s-${i}: ${v}px;\n`));
css += `  --font-ui: '${t.font.ui}';\n  --font-mono: '${t.font.mono}';\n  --font-display: '${t.font.display}';\n}\n`;
mkdirSync(resolve(root, 'frontend/src/styles'), { recursive: true });
writeFileSync(resolve(root, 'frontend/src/styles/tokens.css'), css);

let lua = 'MtaRaceTheme = {\n    color = {\n';
for (const [k, v] of Object.entries(t.color)) lua += `        ${k} = { ${rgb(v).join(', ')} },\n`;
lua += '    },\n    hud = {\n';
for (const [k, v] of Object.entries(t.hud)) lua += `        ${k} = ${v},\n`;
lua += '    },\n}\n\n';
lua += `function MtaRaceTheme.rgba(name, alpha)
    local c = MtaRaceTheme.color[name] or MtaRaceTheme.color.ink
    return tocolor(c[1], c[2], c[3], alpha or 255)
end
`;
writeFileSync(resolve(root, 'client/theme.lua'), lua);

mkdirSync(resolve(root, 'frontend/public/fonts'), { recursive: true });
for (const f of readdirSync(resolve(root, 'assets/fonts')).filter((n) => n.endsWith('.ttf'))) {
  copyFileSync(resolve(root, 'assets/fonts', f), resolve(root, 'frontend/public/fonts', f));
}
console.log('tokens: ok');
