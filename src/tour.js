// Stops of the walking tour: [name, x, z, look-at x, y, z]. East to west along Ahuza, then the landmarks elsewhere in town.
export const STOPS=[
  ['מגדל המגורים שבפינה',622,326,633,9,308],['הקיוסקים, אחוזה',610,320,607,3,308],['בית מישורים ומגדל השעון, אחוזה 96',600,331,588,6.5,305],['שורת החנויות, אחוזה 87',606,331,619,3.3,347],
  ['אחוזה 95',545,320,560,4.5,335],['אחוזה 97',516,309,535,4.3,331],['עיריית רעננה',476,300,469,5,322],['קלאוזנר 1, שיבולת',398,279,412,4.5,297],
  ['חנות התכשיטים, ליד 111',368,276,380,4,290],['הפסל האדום, אחוזה 111',350,266,355,2.5,277],['הבניין הוורוד, אחוזה 110',408,268,396,5,245],['בנק הפועלים ו־Carrefour, אחוזה 112',350,257,360,3.5,243],
  ['בית חב״ד, אחוזה 117',306,246,297,7,268],['שורת הפלאפל ומאוחדת, אחוזה 118',306,247,285,5.5,226],['הפינה המעוגלת והקיוסק, אחוזה 119',262,240,257,6,262],['אחוזה 125',245,238,227,5.5,252],
  ['בית הכנסת הגדול',477,329,489,5,331],['יד לבנים',4,252,-16,5,252],['אנדרטת הנופלים',-112,164,-120,5,174]
].map(([n,x,z,tx,ty,tz])=>({n,x,z,tx,ty,tz}));
// other landmarks: the closest walkable point that has a clear view of them
export function stops(W){const L=[...STOPS];for(const k of W.marks){if(L.some(s=>s.n==k.n||Math.hypot(s.tx-k.x,s.tz-k.z)<22)||/עיריית|השעון/.test(k.n))continue;let m=1e9,o=null;for(const n of W.nodes){const d=Math.hypot(n.x-k.x,n.z-k.z);if(d<20||d>70||d>=m||!W.free(n.x,n.z,.6))continue;const dy=3.4,l=Math.hypot(d,dy),h=W.ph.ray(n.x,n.y+1.7,n.z,(k.x-n.x)/l,dy/l,(k.z-n.z)/l,l);if(h&&(l-h.t>18||h.t<13))continue;const s=W.ph.ray(n.x,n.y+.8,n.z,(k.x-n.x)/d,0,(k.z-n.z)/d,11);if(s||!W.free(n.x,n.z,1.6))continue;m=d;o=n}if(o)L.push({n:k.n,x:o.x,z:o.z,tx:k.x,ty:5,tz:k.z})}return L}
