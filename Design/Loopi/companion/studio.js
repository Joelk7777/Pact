"use strict";
const studio = document.querySelector("main");
const wardrobe = byId("wardrobe");
const handle = byId("handle");
const motionButton = byId("motion");
const reduced = matchMedia("(prefers-reduced-motion: reduce)");
const inventory = {
  Colors: Object.keys(colors),
  Headwear: ["None", "Beanie", "Baseball cap", "Athletic headband"],
  Clothing: ["None", "Hoodie"],
  Accessories: ["None", "Headphones"]
};
let category = "Colors";
let equipped = { Colors: "Ivory", Headwear: "None", Clothing: "None", Accessories: "None" };
let preview;
let paused = false;
let hostActive = true;
let reaction = [];
let blinkTimer;
let sheetIndex = 1;
const heights = [27, 48, 66];

function apply(choices) {
  drawLoopi(choices.Colors, "Neutral", "None", "Still", false);
  byId("accessories").innerHTML = ["Clothing","Headwear","Accessories"].map(slot =>
    '<g id="cosmetic-'+slot.toLowerCase()+'" fill="#302e2d" stroke="#201f1e" stroke-width="4" stroke-linejoin="round" stroke-linecap="round">'+accessories[choices[slot]]+'</g>'
  ).join("");
}
function thumbnail(slot, value) {
  const thumb = svg.cloneNode(true);
  thumb.querySelectorAll("defs,title").forEach(node => node.remove());
  thumb.querySelectorAll("[id]").forEach(node => node.removeAttribute("id"));
  thumb.removeAttribute("aria-labelledby");
  thumb.setAttribute("aria-hidden", "true");
  if (slot !== "Colors") {
    thumb.lastElementChild.lastElementChild.innerHTML =
      '<g fill="#302e2d" stroke="#201f1e" stroke-width="4" stroke-linejoin="round">'+accessories[value]+'</g>';
  }
  const palette = colors[slot === "Colors" ? value : equipped.Colors];
  ["--body","--ribbon","--eyes"].forEach((property,i)=>thumb.style.setProperty(property,palette[i]));
  return thumb;
}
function refresh() {
  apply(preview ? {...equipped,[category]:preview} : equipped);
  for (const button of document.querySelectorAll("nav button")) {
    button.setAttribute("aria-pressed", String(button.dataset.category === category));
  }
  byId("grid").replaceChildren(...inventory[category].map(item => {
    const tile = document.createElement("button");
    tile.className = "tile";
    tile.dataset.equipped = String(item === equipped[category]);
    tile.setAttribute("aria-pressed", String(item === (preview ?? equipped[category])));
    tile.setAttribute("aria-label", item + (item === equipped[category] ? ", equipped" : ""));
    tile.append(thumbnail(category,item), item);
    tile.onclick = () => { preview = item === equipped[category] ? undefined : item; refresh(); act("inspect"); };
    return tile;
  }));
  byId("status").textContent = preview ? preview + " · Preview" : equipped[category] + " · Equipped";
  byId("equip").hidden = byId("cancel").hidden = !preview;
}
function canMove() { return hostActive && !paused && !document.hidden && !reduced.matches; }
const body = byId("figure");
const breath = body.animate([{scale:"1 1"},{scale:"1.008 .984"},{scale:"1 1"}], {duration:3900,iterations:Infinity,easing:"ease-in-out"});
function blink() {
  eyeLayers.forEach(eye => eye.animate([{scale:"1 1"},{scale:"1 .08",offset:.43},{scale:"1 1"}], {duration:145,easing:"ease-in-out"}));
}
function syncMotion() {
  clearTimeout(blinkTimer);
  if (!canMove()) {
    breath.cancel();
    reaction.forEach(animation=>animation.cancel());
    eyeLayers.forEach(eye=>eye.getAnimations().forEach(animation=>animation.cancel()));
    return;
  }
  breath.play();
  blinkTimer = setTimeout(()=>{ blink(); syncMotion(); }, 1900+Math.random()*3800);
}
function act(kind) {
  if (!canMove()) return;
  reaction.forEach(animation=>animation.cancel());
  const inspect = kind === "inspect";
  const timing = {duration: inspect ? 850 : 1080};
  reaction = [
    body.animate([
      {transform:"none"}, {transform:"rotate(2deg) scale(1.034,.96)",offset:.17,easing:"ease-out"},
      {transform:inspect ? "rotate(-6deg) scale(.99,1.015)" : "rotate(-4deg) scale(.98,1.025)",offset:.43,easing:"ease-in-out"},
      {transform:"rotate(-2deg)",offset:.68,easing:"ease-in-out"}, {transform:"none"}
    ],timing),
    byId("face").animate([{translate:"0 0"},{translate:inspect ? "0 5px" : "0 -3px",offset:.36},{translate:"0 0"}],timing),
    byId("left-foot").animate([{rotate:"0deg"},{rotate:"-4deg",offset:.48},{rotate:"0deg"}],timing),
    byId("ground-shadow").animate([{opacity:1},{opacity:.76,offset:.48},{opacity:1}],timing)
  ];
  if (!inspect) {
    const arm = byId("front-arm");
    reaction.push(arm.animate([
      {visibility:"visible",transform:"rotate(38deg) scale(.65)"},
      {visibility:"visible",transform:"rotate(-15deg)",offset:.32},
      {visibility:"visible",transform:"rotate(5deg)",offset:.48},
      {visibility:"visible",transform:"rotate(-18deg)",offset:.65},
      {visibility:"visible",transform:"rotate(38deg) scale(.65)",offset:.96},
      {visibility:"hidden"}
    ],timing));
  }
  blink();
}
document.querySelector("nav").onclick = event => {
  const button=event.target.closest("[data-category]");
  if (button) { category=button.dataset.category; preview=undefined; refresh(); byId("grid").scrollTop=0; }
};
byId("equip").onclick=()=>{ if(preview) { equipped[category]=preview; preview=undefined; refresh(); window.webkit?.messageHandlers?.loopi?.postMessage(equipped); act("greet"); }};
byId("cancel").onclick=()=>{ preview=undefined; refresh(); };

motionButton.onclick=()=>{ paused=!paused; motionButton.setAttribute("aria-pressed",String(paused)); motionButton.textContent=paused?"Resume motion":"Pause motion"; syncMotion(); };
document.addEventListener("visibilitychange",syncMotion);
reduced.addEventListener("change",syncMotion);
function resize(index) {
  sheetIndex=Math.max(0,Math.min(2,index));
  wardrobe.style.height=heights[sheetIndex]+"dvh";
  handle.setAttribute("aria-label","Resize wardrobe · "+["Collapsed","Half expanded","Expanded"][sheetIndex]);
}
let start;
handle.onpointerdown=event=>{ start=event.clientY; handle.setPointerCapture(event.pointerId); };
handle.onpointermove=event=>{
  if (start===undefined) return;
  const height=heights[sheetIndex]+100*(start-event.clientY)/innerHeight;
  wardrobe.style.height=Math.max(27,Math.min(66,height))+"dvh";
};
handle.onpointerup=event=>{ if(start!==undefined) {const delta=start-event.clientY; if (Math.abs(delta)>12) resize(sheetIndex+Math.sign(delta)); else resize((sheetIndex+1)%3); start=undefined;} };
handle.onpointercancel=()=>{ start=undefined; resize(sheetIndex); };
handle.onkeydown=event=>{
  if(event.key==="ArrowUp"||event.key==="ArrowDown") {event.preventDefault();resize(sheetIndex+(event.key==="ArrowUp"?1:-1));}
  if(event.key==="Enter"||event.key===" ") {event.preventDefault();resize((sheetIndex+1)%3);}
};
byId("companion").onclick = () => act("greet");
refresh();
resize(1);
syncMotion();

function configurePact(choices, active) {
  hostActive = active;
  if (choices) {
    for (const slot of Object.keys(inventory)) {
      if (inventory[slot].includes(choices[slot])) equipped[slot] = choices[slot];
    }
    refresh();
  }
  syncMotion();
}
