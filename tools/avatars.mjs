// DiceBear (CC0 stiller) avatarlarını derleme sırasında PNG olarak üretir.
// Kullanım: node avatars.mjs <çıktı klasörü>
import { writeFileSync, mkdirSync } from 'node:fs';
import { createAvatar } from '@dicebear/core';
import * as thumbs from '@dicebear/thumbs';
import * as lorelei from '@dicebear/lorelei';
import { Resvg } from '@resvg/resvg-js';

const out = process.argv[2];
mkdirSync(out, { recursive: true });

// Sıra numaraları profiles.dart içindeki kAvatars ile aynı olmalı.
const seeds = ['Ada', 'Deniz', 'Efe', 'Mina', 'Aras', 'Defne', 'Kuzey', 'Lina'];
const bg = ['b6e3f4', 'c0aede', 'd1d4f9', 'ffd5dc', 'ffdfbf', 'c7f0c2', 'fff1a8', 'bfe9e4'];

const save = (index, style, options) => {
  const svg = createAvatar(style, options).toString();
  const png = new Resvg(svg, { fitTo: { mode: 'width', value: 384 } }).render().asPng();
  writeFileSync(`${out}/${index}.png`, png);
};

seeds.forEach((seed, i) => {
  save(59 + i, thumbs, { seed });
  save(67 + i, lorelei, { seed, backgroundColor: [bg[i]] });
});
