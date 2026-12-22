// dump svg glyphs from mock source to PNG
const fs=require('fs'),{chromium}=require('playwright');const s=fs.readFileSync('index.src.html','utf8');
const grab=(a,b)=>{const i=s.indexOf(a);return s.slice(i,s.indexOf(b,i))};
const W='fill="#f4f1e8"',K='stroke="#1b1f20" fill="none" stroke-linecap="round"';
const G=eval('('+grab("{sword:'M31",";\nconst g=")+')');
const MI=eval('('+grab("{\nmap:",";\nconst IC")+')');
const I=eval('('+grab("{\nsword:'<g",";\nconst isv")+')');
const A=process.argv[2];const orb=(a,b,c,st)=>`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64"><defs><radialGradient id="g" cx=".38" cy=".32"><stop stop-color="${a}"/><stop offset=".5" stop-color="${b}"/><stop offset="1" stop-color="${c}"/></radialGradient></defs><circle cx="32" cy="32" r="28" fill="url(#g)" stroke="${st}" stroke-width="3.5"/></svg>`;
const J=[];for(const k in G)J.push([`icons/stat_${k}`,`<svg viewBox="0 0 40 40"><path d="${G[k]}" fill="#fff"/></svg>`,96]);
for(const k in MI)J.push([`icons/menu_${k}`,`<svg viewBox="0 0 64 64">${MI[k]}</svg>`,128]);
for(const k in I)J.push([`items/${k}`,`<svg viewBox="0 0 72 72">${I[k]}</svg>`,144]);
J.push(['icons/node_open',orb('#fffbe4','#f4cc62','#a86f1c','#fff1c2'),128],['icons/node_next',orb('#ffd7b2','#d3592f','#74200f','#ffd9b8'),128],['icons/node_locked',orb('#8b9390','#5d6463','#33393a','#a9aaa2'),128]);
J.push(['ink/diamond_frame',grab('<svg class="d"',"';").replace('class="d"','').replaceAll('class="fr"','fill="none" stroke="#fff" stroke-width="2.6"'),220]);
J.push(['icons/arrow_left','<svg viewBox="0 0 70 110"><path d="M58 4C40 26 22 42 8 55c16 12 32 28 48 51-10-22-20-38-32-51C36 42 48 24 58 4z" fill="#fff"/></svg>',110,70]);
(async()=>{const b=await chromium.launch();const p=await b.newPage();for(const[n,v,h,w]of J){await p.setViewportSize({width:w||h,height:h});await p.setContent(`<style>*{margin:0}svg{display:block;width:100vw;height:100vh}</style>${v}`);await p.screenshot({path:`${A}/${n}.png`,omitBackground:true})}await b.close();console.log(J.length)})()
