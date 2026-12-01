function options(id, values) {
  byId(id).replaceChildren(...values.map(value => new Option(value,value)));
}
options("color",Object.keys(colors)); options("expression",Object.keys(faces));
options("accessory",Object.keys(accessories));
options("motion",["Still","Idle","Blinking","Waving","Walking","Running","Jumping","Celebrating","Resting"]);
function render() {
  const color=byId("color").value, expression=byId("expression").value, motion=byId("motion").value;
  drawLoopi(color, expression, byId("accessory").value, motion, byId("smile").checked);
  stage.classList.toggle("dark",byId("background").value==="Dark");
  stage.style.setProperty("--size",byId("size").value/100);
  byId("percent").value=byId("size").value+"%";
  byId("look").textContent=color+" · "+expression;
  byId("loopi-title").textContent="Loopi, "+color+", "+expression;
  byId("pause").disabled=motion==="Still";
  byId("pause").textContent=svg.classList.contains("paused")?"Resume motion":"Pause motion";
}
byId("expression").addEventListener("input",()=>{byId("smile").checked=byId("expression").value==="Subtle smile";});
byId("motion").addEventListener("input",()=>svg.classList.remove("paused"));
document.querySelector("form").addEventListener("input",render);
byId("pause").addEventListener("click",()=>{svg.classList.toggle("paused");render();});
byId("reset").addEventListener("click",()=>{document.querySelector("form").reset();svg.classList.remove("paused");render();});
render();
