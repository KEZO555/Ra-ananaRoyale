// Start screen, settings, keys, credits, pause. Works with the mouse or with the arrow keys and Enter.
const $=i=>document.getElementById(i);
// which graphics chip the browser gave us
export const GPU=(()=>{try{const g=document.createElement('canvas').getContext('webgl2',{powerPreference:'high-performance'}),n=g.getParameter(g.getExtension('WEBGL_debug_renderer_info').UNMASKED_RENDERER_WEBGL);g.getExtension('WEBGL_lose_context')?.loseContext();return n}catch{return''}})();
export const STRONG=/RTX|GTX 1[06][678]0|RX [5679]\d{3}|Arc.*[AB]\d{3}|Apple M\d/i.test(GPU),BUILTIN=/Intel(?!.*Arc.*[AB]\d{3})|Radeon\(TM\) Graphics|Vega/i.test(GPU);
export const SET={q:localStorage.rrQ||(STRONG?'high':'med'),sens:+(localStorage.rrs||1),vol:+(localStorage.rrv??.8),diff:+(localStorage.rrd??1)};
export const DIFF=[['קל',.55],['רגיל',.85],['קשה',1.25]],QN={low:'נמוכה',med:'בינונית',high:'גבוהה'};
const loadedQ=SET.q;
const KEYS=[['W A S D','הליכה'],['Shift','ריצה: לחיצה נועלת, לחיצה נוספת משחררת'],['X','ריצה קדימה בלי ידיים'],['C','כריעה, ותוך כדי ריצה החלקה'],['רווח','קפיצה, טיפוס על קיר, מצנח'],['קליק שמאלי','ירי'],['קליק ימני','כיוון'],['R','טעינה'],['1 2 3, גלגלת','החלפת נשק'],['E','נשק, ארגז, שדרוג, עלייה וירידה מקורקינט'],['H','ערכת ריפוי'],['T','פלטת שריון'],['G','רימון'],['M','מפה, ולחיצה עליה מסמנת מקום'],['Z','סימון המקום שמולך'],['N','השתקה'],['Esc','הפסקה']];
const CRED=`<p>מפה: © תורמי OpenStreetMap, רישיון ODbL, <a href="https://www.openstreetmap.org/copyright" target="_blank" rel="noopener">openstreetmap.org/copyright</a></p>
<p>תמונות הרחוב שלפיהן נבנו החזיתות והרחוב המצולם: Mapillary, הצלמים nadavs23 ו־trigSkarim, רישיון CC BY-SA 4.0, עובדו</p>
<p dir="ltr" style="text-align:right">Heights: produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved. SRTM data courtesy of the U.S. Geological Survey.</p>
<p>חיילים ותנועות: Microsoft Rocketbox, © 2020 Microsoft, <a href="./assets/chars/LICENSE.txt" target="_blank" rel="noopener">רישיון MIT</a></p>
<p>אקדח, רובה צלפים, ארגזים, ריהוט רחוב, חומרים ושמיים: Poly Haven, CC0</p><p>three.js ו־Spark, רישיון MIT</p>`;
export function makeMenu(G,act){let page='main',i=0,items=[],from='main';const box=$('lines');
  const save=()=>{if(SET.q!=loadedQ||localStorage.rrQ)localStorage.rrQ=SET.q;localStorage.rrs=SET.sens;localStorage.rrv=SET.vol;localStorage.rrd=SET.diff};
  const back=()=>open(page=='pause'||page=='main'?page:from);
  const PAGES={
    main:()=>[['התחלת משחק',act.play],['סיור ברעננה',()=>open('tour'),'בלי יריבים'],['הגדרות',()=>open('set')],['מקשים',()=>open('keys')],['קרדיטים',()=>open('cred')]],
    pause:()=>[['המשך',act.resume],...(G.tour?[['מעבר למקום אחר',()=>open('tour')],['הרחוב המצולם',act.photo,'בית חב״ד']]:[]),['הגדרות',()=>open('set')],['מקשים',()=>open('keys')],['יציאה לתפריט',act.quit]],
    tour:()=>[['חזרה',back],...G.stops.map((s,k)=>[s.n,()=>act.tour(k)]),...(from=='main'?[['הרחוב המצולם ליד בית חב״ד',act.photo,'16 מ״ב']]:[])],
    set:()=>[['גרפיקה',d=>{const k=Object.keys(QN);SET.q=k[(k.indexOf(SET.q)+(d||1)+3)%3];save();open('set',i)},`<b>${QN[SET.q]}</b>`,1],
      ...(SET.q!=loadedQ?[['החלת הגרפיקה',()=>location.reload(),from=='pause'?'המשחק יתחיל מחדש':'טעינה מחדש']]:[]),
      ['רגישות עכבר',d=>{SET.sens=Math.max(.2,Math.min(3,Math.round((SET.sens+(d||1)*.1)*10)/10));save();open('set',i)},`<b>${SET.sens.toFixed(1)}</b>`,1],
      ['עוצמת קול',d=>{SET.vol=Math.max(0,Math.min(1,Math.round((SET.vol+(d||1)*.1)*10)/10));save();G.audio.volume(SET.vol);open('set',i)},`<b>${Math.round(SET.vol*100)}%</b>`,1],
      ['רמת הבוטים',d=>{SET.diff=(SET.diff+(d||1)+3)%3;save();G.diff=DIFF[SET.diff][1];open('set',i)},`<b>${DIFF[SET.diff][0]}</b>`,1],
      ['מסך מלא',()=>{document.fullscreenElement?document.exitFullscreen():document.documentElement.requestFullscreen?.().catch(()=>{});setTimeout(()=>page=='set'&&open('set',i),300)},`<b>${document.fullscreenElement?'פועל':'כבוי'}</b>`],['חזרה',back]],
    keys:()=>[['חזרה',back]],cred:()=>[['חזרה',back]]};
  function mark(k){i=(k+items.length)%items.length;[...box.querySelectorAll('.line')].forEach((e,n)=>{e.classList.toggle('on',n==i);if(n==i)e.scrollIntoView({block:'nearest'})})}
  function open(p,k=0){if(p=='main'||p=='pause')from=p;page=p;items=PAGES[p]();box.className='page';box.innerHTML=(p=='keys'?`<div class="keys">${KEYS.map(([a,b])=>`<div><b>${a}</b> ${b}</div>`).join('')}</div>`:p=='cred'?`<div class="cred">${CRED}</div>`:'');
    items.forEach(([t,f,s,adj],n)=>{const b=document.createElement('button');b.className='line';b.innerHTML=`<span>${t}</span>${s?`<small>${adj?'‹ ':''}${s}${adj?' ›':''}</small>`:''}`;b.onmousemove=()=>i!=n&&mark(n);b.onclick=e=>{i=n;const r=b.getBoundingClientRect();f(adj&&e.clientX&&e.clientX<r.left+42?1:adj&&e.clientX&&e.clientX<r.left+130?-1:1)};box.append(b)});
    $('menu').querySelector('.logo').style.display=p=='main'||p=='pause'?'':'none';$('menu').querySelector('.sub').style.display=p=='main'?'':'none';if(BUILTIN&&(p=='main'||p=='set'))box.insertAdjacentHTML('beforeend','<div class="weak"><b>הדפדפן משתמש בכרטיס הגרפי החלש.</b> אם יש במחשב כרטיס חזק: הגדרות Windows, מערכת, תצוגה, גרפיקה, להוסיף את הדפדפן ולבחור "ביצועים גבוהים". אחר כך לסגור את הדפדפן לגמרי ולפתוח שוב.</div>');mark(Math.min(k,items.length-1))}
  addEventListener('keydown',e=>{if($('menu').classList.contains('off'))return;const c=e.code;if(c=='ArrowDown')mark(i+1);else if(c=='ArrowUp')mark(i-1);else if(c=='Enter'||c=='Space')items[i][1](1);else if((c=='ArrowLeft'||c=='ArrowRight')&&items[i][3])items[i][1](c=='ArrowLeft'?1:-1);else if(c=='Escape'){if(page!='main'&&page!='pause')back()}else return;e.preventDefault();e.stopImmediatePropagation()});
  return{open,get page(){return page}}}
