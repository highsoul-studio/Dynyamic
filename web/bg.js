// 배경: 노치와 닿는 위쪽은 검정이고, 아래로 갈수록 색이 부드럽게 들어온다.
// 글이 놓이는 쪽은 짙은 색이라 흰 글씨가 읽히고, 캐릭터 뒤만 밝다. [짙은 색, 밝은 색]
const BG = { auto: null, black: ['#000', '#000'], day: ['#2b62a8', '#a9dcf5'], sunset: ['#8a3f58', '#ffb27e'], night: ['#262c66', '#7f88d8'], city: ['#45326f', '#c792e2'], sea: ['#145f72', '#8fe0dc'], forest: ['#2b5f45', '#c2e4a2'], blossom: ['#86446a', '#ffc6da'], snow: ['#3b5c84', '#dcebf7'] };
const SKY = (() => {
  const { sin, cos, PI, min, max } = Math, hex = c => c.length == 4 ? [1, 2, 3].map(i => parseInt(c[i] + c[i], 16)) : [1, 3, 5].map(i => parseInt(c.slice(i, i + 2), 16));
  const mix = (a, b, k) => { const p = hex(a), q = hex(b); return '#' + p.map((v, i) => Math.round(v + (q[i] - v) * k).toString(16).padStart(2, '0')).join(''); }, rgba = (c, a) => `rgba(${hex(c)},${a})`;
  const ease = k => k * k * (3 - 2 * k), rnd = i => { const v = sin(i * 127.1 + 3.7) * 43758.5453; return v - Math.floor(v); };
  // 빛이 가운데서 가장자리로 부드럽게 사라지게 여러 단계로 나눈다
  const soft = (gr, c, top = 1) => { for (let i = 0; i <= 8; i++) gr.addColorStop(i / 8, rgba(c, top * (1 - ease(i / 8)))); return gr; };
  const cloud = (g, x, y, s, c) => { g.beginPath(); for (const [a, b, r] of [[-26, -11, 12], [-7, -20, 19], [17, -13, 14], [32, -8, 8.5]]) { g.moveTo(x + (a + r) * s, y + b * s); g.arc(x + a * s, y + b * s, r * s, 0, 7); } g.roundRect(x - 40 * s, y - 14 * s, 81 * s, 15 * s, 7.5 * s); g.fillStyle = c; g.fill(); };
  const wave = (w, h, y, a, l, p) => [...Array.from({ length: 41 }, (_, i) => [i / 40 * w, y + a * sin(i / 40 * w / l + p)]), [w, h + 9], [0, h + 9]];
  // F: 캐릭터 뒤의 밝은 자리 {x, y, r}, G: 캐릭터가 선 바닥 y
  const back = {
    day: ({ g, w, F, t, see }) => { for (const [i, y, s] of [[0, -.1, .8], [1, .22, .55], [2, -.32, .5]]) { const x = (F.x + (i - 1) * F.r * .62 + t * 5 + w) % (w + 120) - 60, Y = F.y + y * F.r; cloud(g, x, Y, s * F.r / 110, rgba('#ffffff', .5 * see(x, Y))); } },
    sunset: ({ g, P, F, t }) => { g.beginPath(); g.arc(F.x, F.y + F.r * .02, F.r * .5, 0, 7); g.fillStyle = rgba('#ffe3a3', .85); g.fill(); for (const [x, y, l] of [[-.62, -.12, .34], [.5, .05, .4], [-.5, .16, .3]]) P(ell(F.x + x * F.r + 5 * sin(t * .4 + x), F.y + y * F.r, l * F.r / 2, 4.5), rgba('#fff1d6', .7)); },
    city: ({ P, w, F, G, c, see }) => { for (let i = 0; i < 15; i++) { const x = F.x + (i - 7) * F.r * .16, bw = F.r * .165, bh = F.r * (.25 + .42 * rnd(i + 3)), y = G - bh, far = Math.abs(i - 7) / 7, k = mix(c[1], c[0], .45 + .5 * far); if (x < -bw || x > w) continue; P([[x, G + 4], [x, y + bh / 2], [x, y], [x + bw / 2, y], [x + bw, y], [x + bw, y + bh / 2], [x + bw, G + 4]], k); for (let j = 0; j < 8; j++) if (rnd(i * 9 + j) > .5) { const wx = x + bw * (j % 2 ? .62 : .22), wy = y + 9 + (j >> 1) * F.r * .085; if (wy < G - 10) P([[wx, wy], [wx + bw * .2, wy], [wx + bw * .2, wy + bw * .26], [wx, wy + bw * .26]], rgba('#ffe08a', (.9 - .5 * far) * see(wx, wy))); } } },
    sea: ({ P, w, h, G, c, F, t }) => { P(wave(w, h, G - F.r * .2, 4, 26, t * .7), mix(c[0], c[1], .42)); P(wave(w, h, G - F.r * .11, 5, 31, -t * .9), mix(c[0], c[1], .24)); },
    forest: ({ P, w, F, G, c }) => { for (const [x, s, k] of [[-.68, .8, .3], [-.44, 1.15, .42], [.42, 1.2, .42], [.66, .85, .3], [.88, 1.05, .2], [-.92, .95, .14]]) { const X = F.x + x * F.r, H = F.r * .5 * s, C = mix(c[0], c[1], k); if (X > w + 40 || X < -40) continue; P([[X - 3, G + 4], [X - 3, G - H * .4], [X + 3, G - H * .4], [X + 3, G + 4]], mix(C, '#3a2a20', .4)); P(smooth([[X - H * .3, G - H * .25], [X - H * .27, G - H * .62], [X, G - H], [X + H * .27, G - H * .62], [X + H * .3, G - H * .25], [X, G - H * .17]], 1, 4), C); } }
  };
  // 떨어지거나 반짝이는 것은 검은 부분 위에도 옅게 보인다
  const fall = (n, w, h, t, v, f) => { for (let i = 0; i < n; i++) { const s = .6 + .8 * rnd(i + 40), y = (rnd(i) * h + t * v * s) % (h + 20) - 10, x = (rnd(i + 80) * w + 12 * sin(t * .8 + i * 2)) % w; f(x, y, s, i, max(0, min(1, (y - 20) / (h * .4)))); } };
  const front = {
    night: ({ g, P, w, h, F, G, t, see }) => { const x = F.x + F.r * .5, y = F.y - F.r * .3, m = F.r * .11; g.beginPath(); g.arc(x, y, m, -1.341, 2.644); g.arc(x - m * .42, y - m * .32, m * .92, 2.093, -.79, true); g.fillStyle = '#ffe9a8'; g.fill(); for (let i = 0; i < 26; i++) { const x = rnd(i + 20) * w, y = 30 + rnd(i) * (G - 50), r = 1.1 + 1.5 * rnd(i + 50); P(ell(x, y, r, r, 0, 8), rgba('#fff6cf', (.35 + .4 * (.5 + .5 * sin(t * 1.7 + i * 2))) * see(x, y))); } },
    blossom: ({ P, w, h, t, see }) => fall(w / 22 | 0, w, h, t, 17, (x, y, s, i, a) => P(ell(x, y, 5.5 * s, 3.2 * s, t * .9 + i, 9), rgba(i % 3 ? '#ffd3e2' : '#ff9fc0', a * .8 * see(x, y)))),
    snow: ({ P, w, h, t, see }) => fall(w / 17 | 0, w, h, t, 21, (x, y, s, i, a) => P(ell(x, y, 2.9 * s, 2.9 * s, 0, 9), rgba('#ffffff', a * .85 * see(x, y))))
  };
  const spot = { ten: [0, .6, .92], five: [0, .56, 1.02], rest: [0, .6, .95], ok: [0, .6, .85], two: [10, .36, .52], late: [0, .36, .52], hi: [0, .55, .8] };
  const paint = (g, { w, h, dpr, scene, at, bg, own, t, f }) => {
    const c = BG[bg] || own, s = spot[scene]; g.save(); g.scale(dpr, dpr);
    if (bg != 'black' && s) {
      const F = { x: at[0] + s[0], y: h * s[1], r: s[2] * h }, G = scene == 'five' ? h + 6 : at[1] - 5, L = { g, w, h, F, G, t, c };
      // 글이 놓이는 쪽에서는 잔 그림(구름·창문·별·꽃잎·눈)을 거의 지운다: 가운데 카드는 바닥 아래, 완료는 오른쪽, 나머지는 왼쪽
      L.see = (x, y) => scene == 'hi' ? 1 : scene == 'two' || scene == 'late' ? ease(max(0, min(1, (G - y) / 24))) : .15 + .85 * ease(max(0, min(1, .65 / .3 - (scene == 'ok' ? x - F.x : F.x - x) / F.r / .3)));
      g.fillStyle = c[0]; g.fillRect(0, 0, w, h);
      g.save(); g.translate(F.x, F.y); g.scale(1.15, 1); g.fillStyle = soft(g.createRadialGradient(0, 0, 0, 0, 0, F.r), c[1]); g.fillRect(-w * 2, -h, w * 4, h * 2); g.restore();
      const R = HAND(g, { x: 0, g: 0, S: 1, f }), P = L.P = (q, k, o) => R.poly(q.map(([x, y]) => [x, -y]), k, { w: 0, ...o });
      back[bg]?.(L);
      if (scene != 'five' && scene != 'hi') { P(wave(w, h, G, 1.6, 47, 1), mix(c[0], '#000000', .34)); R.line(wave(w, h, G, 1.6, 47, 1).slice(0, 41).map(([x, y]) => [x, -y]), 3, bg == 'snow' ? '#eef6fd' : mix(c[0], c[1], .38)); }
      // 노치 높이까지는 완전한 검정, 그 아래로 서서히 걷힌다
      const n = min(38, h * .2), e = scene == 'two' || scene == 'late' ? 215 : h * .82, k = g.createLinearGradient(0, 0, 0, e); k.addColorStop(0, '#000'); for (let i = 0; i <= 10; i++) k.addColorStop((n + (e - n) * i / 10) / e, rgba('#000000', 1 - ease(i / 10)));
      g.fillStyle = k; g.fillRect(0, 0, w, e); front[bg]?.(L);
    } else { g.fillStyle = '#000'; g.fillRect(0, 0, w, h); }
    g.restore();
  };
  return { paint };
})();
