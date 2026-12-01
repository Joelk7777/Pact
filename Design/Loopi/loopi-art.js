"use strict";
const byId = id => document.getElementById(id);
const stage = byId("stage");
const svg = stage.querySelector("svg");
const colors = {
  Ivory:["#F3EEE5","#242424","#242424"], Platinum:["#C6CBD2","#4A4F58","#292D34"],
  Onyx:["#25262B","#E8E8EC","#F5F5F5"], Midnight:["#28374E","#8E9DB4","#F5F5F5"],
  Sandstone:["#DDC7A9","#685342","#40362B"], Crimson:["#9F3545","#F0D6D5","#F9EEEE"],
  Frost:["#DEEAF1","#657F95","#344B5F"], "Obsidian Gold":["#272727","#C6A36C","#E8D9BC"],
  Ghost:["#F9F9FC","#B6B8C4","#6C6E7A"], Mocha:["#B99D85","#49382F","#30251F"],
  Eclipse:["#161619","#777B87","#FFFFFF"], Slate:["#748091","#D6DCE4","#20252C"]
};
const eyeLayers = ["left-eye","right-eye"].map(byId);
const originalEyes = eyeLayers.map(layer => layer.innerHTML);
const arch = 'M-10 4 Q0 -18 10 4', closed = 'M-10 -4 Q0 12 10 -4';
const faces = {
  Neutral:[], "Subtle smile":[], Happy:[arch,arch], Excited:['M-12 5 Q0 -23 12 5','M-12 5 Q0 -23 12 5'],
  Focused:['M-11 -13 L4 -5 V6','M11 -13 L-4 -5 V6'], Calm:[closed,closed],
  Sleeping:['M-12 0 Q0 8 12 0','M-12 0 Q0 8 12 0'], Surprised:['M0 -20 V17','M0 -20 V17'],
  Proud:[arch,arch], Winking:[null,closed], Supportive:['M-10 3 Q-3 -12 9 -4','M-9 -4 Q3 -12 10 3'],
  Curious:[null,'M0 -20 V1']
};
const accessories = {
  None:'',
  Headphones:'<path d="M112 301 C93 116 356 65 401 242" fill="none" stroke-width="18"/><path d="M110 301 C104 147 345 84 395 239" fill="none" stroke="#67625d" stroke-width="5"/><rect x="88" y="273" width="42" height="71" rx="21" fill="#484540" transform="rotate(8 109 308)"/><path d="M399 226 Q427 228 419 268 Q414 287 405 284Z"/>',
  Beanie:'<path d="M118 248 C126 191 171 130 205 123 C216 102 254 101 273 121 C321 117 378 149 392 195 L367 202Z" fill="#3a3837"/><path d="M172 199 Q197 148 220 130 M214 176 Q230 136 246 124 M263 165 Q267 135 261 123" fill="none" stroke="#55514e" stroke-width="3"/><path d="M117 230 Q201 156 374 177 Q392 179 399 201 Q232 183 111 267 Q105 249 117 230Z" fill="#484542"/>',
  "Athletic headband":'<path d="M112 260 Q220 185 395 191 L403 214 Q242 204 107 282Z" fill="#343332"/><path d="M302 193 l-9 12 m22 -13 l-8 11" fill="none" stroke="#eee8dd" stroke-width="5"/>',
  "Baseball cap":'<path d="M118 253 Q135 148 234 138 Q315 124 365 179 L347 198 Q201 207 118 253Z" fill="#393837"/><path d="M118 253 Q217 180 355 171 Q402 160 436 178 Q460 196 414 207 Q362 208 332 201 Q214 209 118 253Z" fill="#272625"/><path d="M168 216 Q175 175 203 151" fill="none" stroke="#575451" stroke-width="3"/>',
  Hoodie:'<path d="M116 347 Q118 396 181 410 L233 454 L172 459 Q109 425 116 347Z M408 350 Q399 394 323 423 L271 455 L337 449 Q411 416 408 350Z" fill="#484541"/><path d="M128 391 Q159 412 181 415 L229 452 L213 463 Q151 451 128 421Z M395 392 Q361 414 324 428 L279 454 L296 462 Q368 446 395 415Z" fill="#353330"/><path d="M186 423 l-3 23 m140 -17 l3 20" fill="none" stroke="#c5bdb3" stroke-width="4"/>'
};
function drawLoopi(color, expression, accessory, motion, smile) {
  ["--body","--ribbon","--eyes"].forEach((key,i)=>svg.style.setProperty(key,colors[color][i]));
  const eyes=faces[expression];
  eyeLayers.forEach((layer,i)=>{
    const x=i ? 328.5 : 270.5;
    layer.innerHTML=eyes[i] ? '<path transform="translate('+x+' 253)" d="'+eyes[i]+'" fill="none" stroke="var(--eyes)" stroke-width="'+(expression==="Surprised"?13:8)+'" stroke-linecap="round" stroke-linejoin="round"/>' : originalEyes[i];
  });
  const accent=byId("expression-accent");
  if(accent) accent.remove();
  const marks={Proud:'M413 153 Q416 142 418 134 Q421 148 430 151 Q420 154 417 165 Q415 157 407 154Z', Excited:'M409 163 l9 -11 M417 174 l12 -4', Surprised:'M410 163 l11 -13 M421 175 l9 -3'};
  if(marks[expression]) byId("face").insertAdjacentHTML("beforeend",'<path id="expression-accent" d="'+marks[expression]+'" fill="none" stroke="var(--eyes)" stroke-width="4" stroke-linecap="round"/>');
  byId("mouth").setAttribute("visibility",smile?"visible":"hidden");
  byId("accessories").innerHTML='<g fill="#302e2d" stroke="#201f1e" stroke-width="4" stroke-linejoin="round" stroke-linecap="round">'+accessories[accessory]+'</g>';
  svg.dataset.motion=motion.toLowerCase();
}
