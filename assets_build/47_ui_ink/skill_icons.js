// 战斗武学栏的招式图标（看板 #50）：白色 + 透明底，颜色由游戏里的着色器染。
// 用法：node skill_icons.js ../../demos/godot-cuihu/assets/ui
const fs = require('fs'), { chromium } = require('playwright');
const A = process.argv[2], sil = n => 'data:image/png;base64,' + fs.readFileSync(`${A}/silhouettes/${n}.png`).toString('base64');
const BL = 'M0-27l3.2 8v26h-6.4v-26zM-7.5 8.500q7.500-3 15 0v3.500h-15zM-2 13h4v9l-2 2.500-2-2.500z';
const sword = (x, y, a, k = 1) => `<path transform="translate(${x} ${y}) rotate(${a}) scale(${k})" d="${BL}"/>`;
const dots = l => l.map(([x, y, r]) => `<circle cx="${x}" cy="${y}" r="${r}"/>`).join('');
// 一只张开的手掌（指头朝上，中心在 0,0，高约 44）；一只朝右打的拳头
const palm = (x, y, a, k = 1, o = 1) => `<g opacity="${o}" transform="translate(${x} ${y}) rotate(${a}) scale(${k})"><path d="M-10-2v-14a2.700 2.700 0 0 1 5.400 0v11h1v-16a2.700 2.700 0 0 1 5.400 0v16h1v-15a2.700 2.700 0 0 1 5.400 0v16h1v-10a2.500 2.500 0 0 1 5 0v18c0 9-5 14-12 14-8 0-11-4-14-10l-7-12c-2-4 3-6 5-3z"/></g>`;
const J = {
  basic_thrust: sword(33, 33, 45, 1.12) + `<g opacity=".6"><path d="M5 27c10-2 18-7 26-16-4 11-13 18-26 16zM3 40c6 0 11-2 16-6-3 7-9 10-16 6zM34 60c1-7 4-12 9-17 0 8-3 14-9 17z"/></g><path d="M56 2l1.500 5L62 8.500 57.500 10 56 15l-1.500-5L50 8.500 54.500 7z"/>` + dots([[13, 17, 1.500], [44, 57, 1.300]]),
  dragon_pierce: `<path d="M6 54c14 4 26-2 25-13-1-9-13-8-12-17C20 13 34 7 47 11l-3-7 8 6 8 1-4 7-8 5c-1-5-6-6-11-4-6 2-7 6-3 10 9 8 7 20-3 26-8 5-18 4-25-1z"/><g opacity=".6"><path d="M41 31l19-10-13 16zM45 43l15-4-16 11zM17 34C9 33 5 27 5 19c4 6 8 9 13 10zM12 14c4-5 9-8 15-9-5 4-8 7-10 11z"/></g>` + dots([[56, 52, 1.600], [49, 57, 1.200], [7, 45, 1.400]]),
  cuihu_sweep: `<path d="M3 43C8 15 36 1 62 13 41 12 25 23 19 48c-3 8-15 4-16-5z"/><g opacity=".62"><path d="M23 56c4-17 18-28 38-31-15 7-24 16-28 31-2 6-10 6-10 0zM41 58c3-9 9-16 20-19-7 6-11 12-13 19-1 4-7 4-7 0z"/></g>` + dots([[11, 11, 1.600], [17, 6, 1.100], [56, 52, 1.500]]),
  sword_array_ult: [-62, 62].map(a => `<g opacity=".6">${sword(32 + 21 * Math.sin(a * Math.PI / 180), 48 - 21 * Math.cos(a * Math.PI / 180), a, .72)}</g>`).join('') + [-31, 31].map(a => sword(32 + 23 * Math.sin(a * Math.PI / 180), 50 - 23 * Math.cos(a * Math.PI / 180), a, .84)).join('') + sword(32, 28, 0, 1.040) + `<g fill="none" stroke="#fff" opacity=".7"><path stroke-width="2.200" d="M8 53c12 8 36 8 48 0"/><path stroke-width="1.400" d="M17 60c9 4 21 4 30 0"/></g>`,
  snow_qinggong: `<image href="${sil('dai')}" x="6" y="0" width="60" height="60"/><g opacity=".6"><path d="M2 22c8 0 14-1 20-4-5 5-12 7-20 4zM0 34c8 1 14 0 20-3-5 6-13 7-20 3zM2 47c7 1 12 0 17-3-4 6-11 7-17 3zM14 60c12-3 26-3 40 0-14 3-28 3-40 0z"/></g>`,
  qi_channel: `<image href="${sil('sit')}" x="8" y="10" width="48" height="48"/><g fill="none" stroke="#fff" stroke-linecap="round" opacity=".75"><path stroke-width="3" d="M13 47A25 25 0 0 1 20 11"/><path stroke-width="3" d="M51 47A25 25 0 0 0 44 11"/><path stroke-width="1.600" d="M6 40A29 29 0 0 1 12 12M58 40A29 29 0 0 0 52 12"/></g><path d="M32 1c4 5 4 8 0 11-4-3-4-6 0-11z"/>`,
  taiji_sword: `<path opacity=".75" fill="none" stroke="#fff" stroke-width="2" d="M32 5a27 27 0 1 0 .01 0z"/><path d="M32 9a23 23 0 0 1 0 46 11.500 11.500 0 0 1 0-23 11.500 11.500 0 0 0 0-23zM32 40a3.500 3.500 0 1 0 .01 0z" fill-rule="evenodd"/><circle cx="32" cy="20.500" r="3.500"/>` + `<g opacity=".6">${sword(9, 9, -45, .5)}${sword(55, 55, 135, .5)}</g>`,
  taiyi_sword: sword(25, 39, 45, .95) + `<g transform="translate(47 17)">${[0, 72, 144, 216, 288].map(a => `<path transform="rotate(${a})" d="M0-2c-5-4-4-10 0-14 4 4 5 10 0 14z"/>`).join('')}</g>`,
  liuyun_sword: sword(33, 31, 62, 1.06) + `<g opacity=".72"><path d="M2 24c8-10 17-11 24-5 6 5 12 4 15-2 1 9-8 14-17 9-8-5-14-4-22-2zM18 49c9-9 18-9 25-4 7 4 13 2 17-5 1 11-9 17-19 12-8-4-15-5-23-3zM4 39c6-5 12-5 17-2-6 1-11 2-17 2z"/></g>`,
  liangyi_sword: `<path d="M5 8c24 4 43 20 53 49C42 38 25 24 5 8z"/><g opacity=".6"><path d="M59 8C35 12 16 28 6 57 22 38 39 24 59 8z"/></g><path d="M32 22l2.500 7L42 32l-7.500 3L32 42l-2.500-7L22 32l7.500-3z"/>` + dots([[32, 9, 1.600], [32, 56, 1.600], [9, 32, 1.300], [55, 32, 1.300]]),
  zhenwu_sword: `<g transform="translate(32 36) rotate(180) scale(1.12)"><path d="${BL}"/></g>` + (P => `<g opacity=".62"><path fill="none" stroke="#fff" stroke-width="1.400" d="M${P.map(p => p.join(' ')).join('L')}"/>${P.map(([x, y]) => `<path transform="translate(${x} ${y})" d="M0-5l1.300 3.700L5 0 1.300 1.300 0 5-1.300 1.300-5 0-1.300-1.300z"/>`).join('')}</g>`)([[5, 14], [14, 7], [22, 11], [42, 9], [44, 20], [57, 22], [59, 10]]) + `<g fill="none" stroke="#fff" opacity=".7"><path stroke-width="2.200" d="M8 55c12 8 36 8 48 0"/><path stroke-width="1.400" d="M17 51c9 4 21 4 30 0"/></g>`,
  heyun_step: `<path d="M9 57C10 38 22 14 55 5c3 9 0 18-6 24l-8 1 5 3c-3 4-7 7-11 9l-8 0 4 3c-5 2-10 3-14 3l-5 9z"/><path fill="none" stroke="#233" stroke-width="1.600" d="M13 51C20 36 32 21 48 12"/><g opacity=".6"><path d="M36 54c8-3 17-3 26 0-9 3-18 3-26 0zM44 62c5-2 11-2 16 0-5 2-11 2-16 0zM3 21c5-2 11-2 16 0-5 2-11 2-16 0z"/></g>`,
  tiyun_zong: `<image href="${sil('dai')}" x="20" y="-4" width="44" height="44"/>` + [[12, 56, 1], [27, 48, .85], [40, 39, .7]].map(([x, y, k], i) => `<path opacity="${.6 + i * .15}" transform="translate(${x} ${y}) scale(${k})" d="M-14 3c-3-5 2-9 6-7 1-6 10-7 12-1 5-2 9 1 8 5 4 0 4 5 0 6h-22c-3 0-5-1-4-3z"/>`).join(''),
  wudang_fist: `<path d="M3 24h15v18H3z" opacity=".6"/><path d="M20 20c0-4 3-6 7-6h13c3 0 5 2 5 5 3 0 5 2 5 5s-1 4-2 5c2 1 3 3 2 6-1 2-2 3-4 3 1 4-1 7-5 7H27c-4 0-7-2-7-6z"/><path fill="none" stroke="#233" stroke-width="1.600" d="M34 21h11M35 29h13M35 37h11M31 17v24"/><g fill="none" stroke="#fff" stroke-linecap="round" opacity=".7"><path stroke-width="2.600" d="M54 14c5 11 5 24 0 36"/><path stroke-width="1.800" d="M60 20c3 8 3 16 0 24"/></g>`,
  cotton_palm: palm(17, 25, -26, .74, .5) + palm(49, 25, 26, .74, .5) + palm(33, 34, 0, 1.08),
  acupoint_hand: `<path d="M2 50l12-16c3-4 7-5 11-5l27-12c4-1 5 4 2 6L36 33l9 1c4 1 4 6 0 6l-3 0c3 2 2 6-1 6l-4 0c2 3 0 6-3 6H22L12 60z"/>` + `<path fill="none" stroke="#fff" stroke-width="1.600" opacity=".7" d="M14 8l16 5 12-8"/>` + [[14, 8], [30, 13], [42, 5]].map(([x, y]) => `<circle cx="${x}" cy="${y}" r="3.600"/>`).join('') + `<path d="M58 6l1.600 5L64 13l-4.400 1.700L58 20l-1.600-5.300L52 13l4.400-2z"/>`,
  taiji_fist: `<g fill="none" stroke="#fff" stroke-linecap="round" opacity=".7"><path stroke-width="3" d="M9 44A26 26 0 0 1 40 7M55 20A26 26 0 0 1 24 57"/><path stroke-width="1.600" d="M4 36A29 29 0 0 1 22 5M60 28A29 29 0 0 1 42 59"/></g>` + palm(23, 26, -90, .66) + palm(41, 39, 90, .66),
  hunyuan_palm: [0, 60, 120, 180, 240, 300].map(a => palm(32 + 19 * Math.sin(a * Math.PI / 180), 32 - 19 * Math.cos(a * Math.PI / 180), a, .58, a % 120 ? .62 : 1)).join('') + `<circle cx="32" cy="32" r="5.500"/><circle cx="32" cy="32" r="8.500" fill="none" stroke="#fff" stroke-width="1.400" opacity=".7"/>`,
};
(async () => {
  const b = await chromium.launch(), p = await b.newPage({ viewport: { width: 256, height: 256 } });
  fs.mkdirSync(`${A}/skills`, { recursive: true });
  for (const k in J) {
    await p.setContent(`<style>*{margin:0}svg{display:block;width:100vw;height:100vh}</style><svg viewBox="-3 -3 70 70" fill="#fff">${k == 'sword_array_ult' ? `<g transform="translate(32 32) scale(.8) translate(-32 -32)">${J[k]}</g>` : J[k]}</svg>`);
    await p.waitForTimeout(150);
    await p.screenshot({ path: `${A}/skills/${k}.png`, omitBackground: true });
  }
  await b.close();
})();
