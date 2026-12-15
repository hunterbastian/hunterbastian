'use strict';
const view=document.querySelector('canvas'),ctx=view.getContext('2d',{alpha:false});
const {sin,cos,abs,max,min,floor,exp,pow}=Math;
const clamp=(v,l=0,h=1)=>max(l,min(h,v)),mix=(a,b,t)=>a+(b-a)*t;
let seed=7121;
function rand(){seed=seed*16807%2147483647;return seed/2147483647}
const table=Float32Array.from({length:65536},()=>rand()-.5);
function n(x,y){
 const i=floor(x),j=floor(y),k=i+j*317;
 x-=i;y-=j;
 return mix(mix(table[k&65535],table[k+1&65535],x),mix(table[k+317&65535],table[k+318&65535],x),y)
}
function noise(x,y){return n(x,y)+.48*n(x*2.2,y*2.2)+.235*n(x*4.8,y*4.8)+.115*n(x*10,y*10)+.055*n(x*21,y*21)}
function layer(w=W,h=H){let a=document.createElement('canvas');a.width=w;a.height=h;return a.getContext('2d')}
function color(a,b,f){return a.map((c,i)=>mix(c,b[i],clamp(f)))}
function rgb(c){return 'rgb('+c.map(Math.round).join(',')+')'}
const peaks=[
[-1.6,.4,-.48,.28,-.29,.355,-.23,.28,-.16,.33,-.065,.20,.09,.26,.24,.36,.46,.29,1.6,.35],
[-1.6,.37,-.68,.45,-.5,.26,-.35,.4,-.2,.13,-.11,.085,.015,.36,.056,.39,.105,.469,.146,.405,.162,.425,.207,.33,.258,.38,.39,.18,.48,.29,.66,.55,.79,.38,.94,.45,1.6,.3],
[-1.6,.45,-.77,.34,-.51,.51,-.445,.385,-.39,.36,-.33,.245,-.29,.262,-.19,.13,-.1,.011,-.04,-.04,.18,-.03,.32,.19,.36,.17,.44,.31,.64,.48,.8,.34,1.6,.5],
[-1.6,.36,-.58,.25,-.41,.155,-.32,.107,-.23,.025,-.165,-.045,.085,-.06,.24,.045,.4,.137,.59,.196,1.6,.38]
];
let W,H,w,h,rocks,land,scene,water,cloud,bank;
function mountain(id){
 const g=layer(W,H),pixels=g.createImageData(W,H),buf=pixels.data,p=peaks[id];
 const fog=[[185,183,172],[115,134,139],[67,91,100],[33,60,64]][id];
 const profile=new Float32Array(W),prev=new Float32Array(W);
 for(let i=0,k=0;i<W;i++){
  let x=(i-W*.5)/H;
  while(k<p.length-4&&p[k+2]<x)k+=2;
  profile[i]=mix(p[k+1],p[k+3],clamp((x-p[k])/(p[k+2]-p[k])))
 }
 const depth=180;
 for(let j=0;j<=depth;j++){
  let z=j/depth,last=0;
  for(let i=0;i<W;i++){
   const x=(i-W*.5)/H,xx=x+.09*z*sin(19*x+id)+.032*z;
   let q=profile[clamp(Math.round(xx*H+W/2),0,W-1)];
   let u=xx*12+id*21+z*.11,v=z*4.3+id*5;
   let f=noise(u,v),r=abs(noise(3*u+f,1.7*v));
   let height=q*(1-.97*z**1.38)+(.096*f+.049*r-.01)*clamp(q*8)-.018*z;
   const shoreBlend=clamp((z-.76)/.24);
   if(profile[i]>0)height=mix(height,-.055,shoreBlend*shoreBlend);
   let y=H*(.654+.011*id-height),old=prev[i];
   prev[i]=y;
   const sx=y-last,sz=(y-old)*depth/H;
   last=y;
   if(j&&y<=old&&j!==depth)continue;
   if(j===depth && (id===0||profile[i]>0)) y=H*.69;
   let light=clamp((-.68*sx-.56*sz+.34)/Math.sqrt(.43+sx*sx+sz*sz));
   let snow=clamp((height-.232+.055*f+.08*r-.058*abs(sx)-.12*sz+.04*n(x*360,z*270))*36);
   let a=clamp(1-height*6+f*.43)*.59;
   let haze=clamp([.82,.31,.12,.02][id]+.58*exp(-max(height,0)*9)*(1-id*.29));
   let d=clamp(.2+light*.81+f*.18+r*.14);
   const red=mix(mix(mix(36,226,d),57+light*120,a),175+light*95,snow);
   const green=mix(mix(mix(49,182,d),72+light*98,a),185+light*78,snow);
   const blue=mix(mix(mix(64,145,d),60+light*46,a),186+light*58,snow);
   const R=mix(red,fog[0],haze),G=mix(green,fog[1],haze),B=mix(blue,fog[2],haze);
   for(let row=floor(j?old:y);row<=y&&row<=H*.69;row++){
    const b=4*(row*W+i);
    buf[b]=R;buf[b+1]=G;buf[b+2]=B;buf[b+3]=255
   }
  }
 }
 g.putImageData(pixels,0,0);
 if(id>0){
  for(let i=0;i<W;i++){
   if(profile[i]<=0)continue;
   const size=clamp(profile[i]*13)*(.015+.015*id+.036*noise(i/H*9,id+6));
   const top=(.69-size)*H;
   g.fillStyle=['','#70858a','#40575a','#263e43'][id];
   g.fillRect(i,top,1,.692*H-top);
   if(rand()<.5)pine(g,i,top+2,(.002+rand()*.004*id)*H,g.fillStyle)
  }
 }
 if(id===0){
   g.fillStyle='#afb3af';g.fillRect(0,H*.61,W,H*.1)
 }
 return g.canvas
}
function pine(g,x,y,size,tone){
 g.fillStyle=tone;g.fillRect(x,y-size,1,size);
 for(let i=1;i<size;i+=1.3){const b=(.045+rand()*.19)*i;g.fillRect(x-b,y-size+i,2*b,1.6)}
}
function shore(){
 const g=layer(),base=.831*H,c=W/2+min(w*.29,.41*H);
 for(let x=0;x<W;x++){
  const dx=(x-c)/H;
  if(dx<-.18)continue;
  let y=base-H*(.027+dx*.16+.018*noise(x*.035,17))*clamp((dx+.18)*10);
  g.fillStyle='#203739';g.fillRect(x,y,1,base-y+rand()*2);
  if(rand()<.43)pine(g,x,y+3,(.013+rand()**2*.12)*H*clamp((dx+.18)*6)*clamp(abs(dx)*13+.13),'#1c3435')
 }
 const s=H*.049;
 g.save();g.translate(c,base-H*.025);g.scale(s,s);
 g.fillStyle='#872e20';g.fillRect(-.5,-.48,1,.5);
 g.fillStyle='#532c24';g.fillRect(.24,-.48,.28,.52);
 g.fillStyle='#20252a';g.fillRect(-.31,-.95,.08,.36);
 g.beginPath();g.moveTo(-.6,-.46);g.lineTo(-.43,-.82);g.lineTo(.38,-.82);g.lineTo(.61,-.46);g.fill();
 g.fillStyle='#e4ceb2';g.fillRect(-.59,-.49,.87,.03);
 for(let x of [-.36,-.1,.36]){g.fillStyle='#ffd48b';g.fillRect(x,-.34,.11,.15)}
 g.restore();return g.canvas
}
function setup(){
 seed=12345;
 H=min(800,max(460,Math.round(innerHeight*1.04)),Math.round(1880*innerHeight/innerWidth));
 h=H;w=Math.round(innerWidth/innerHeight*h);W=w+Math.ceil(H*.36);
 view.width=w;view.height=h;scene=layer();water=layer();land=layer();rocks=peaks.map((_,i)=>mountain(i));bank=shore();
 cloud=layer(720,90);
 for(let i=0;i<720;i++)for(let j=0;j<90;j++){
  cloud.fillStyle='rgba(255,245,224,'+clamp((noise(i/75,j/13)+.1)*.85*sin(j/90*Math.PI)**2)+')';cloud.fillRect(i,j,1,1)
 }
}

let X=0,Y=0,tx=0,ty=0,mode=1,day=0,night=0,clock=0,press,events=[];
const reduced=matchMedia('(prefers-reduced-motion: reduce)').matches;
function paint(t){
 if(reduced)t=0;
 let g=scene,px=W*.5-min(w*.265,H*.24)+X*H*.012,py=(.257-.104*day+Y*.02)*H;
 const sky=g.createLinearGradient(0,0,0,H*.68);
 const tint=(a,b,c)=>rgb(color(color(a,b,day),c,night));
 sky.addColorStop(0,tint([65,98,127],[58,112,152],[8,16,37]));
 sky.addColorStop(.55,tint([248,182,132],[169,207,218],[26,60,82]));
 sky.addColorStop(1,tint([255,225,160],[244,242,215],[86,104,128]));
 g.fillStyle=sky;g.fillRect(0,0,W,H);
 if(night>.001){
  for(let i=0;i<390;i++){g.fillStyle='rgba(245,247,255,'+(night*(.55+.35*sin(i*47+t)))+')';g.fillRect((table[i]+.5)*W,(table[i+1000]+.5)*H*.5,1.35,1.35)}
  for(let i=0;i<W;i+=2){
   const x=i/H,a=.185+.067*sin(5*x+.27*t)+.046*sin(8*x-.2*t)+.009*n(28*x,t*.25);
   let veil=g.createLinearGradient(0,(a-.21)*H,0,(a+.064)*H);
   veil.addColorStop(0,'#9278ff00');veil.addColorStop(.76,'#61ffc9');veil.addColorStop(1,'#45eac500');
   g.fillStyle=veil;g.globalAlpha=night*clamp(.53+.25*sin(x*8+.5*t)+.3*n(i*.21,t*.3));g.fillRect(i,0,2,H*.53)
  }
  g.globalAlpha=1
 }
 const glow=g.createRadialGradient(px,py,0,px,py,H*.32);
 glow.addColorStop(0,'#fff1bda6');glow.addColorStop(1,'#ffd59200');
 g.globalAlpha=1-night;g.fillStyle=glow;g.fillRect(0,0,W,H*.69);
 g.fillStyle='#fff6d0';g.beginPath();g.arc(px,py,H*.039,0,7);g.fill();g.globalAlpha=1;
 function mist(y,scale,alpha,speed){
  const width=1.65*H,shift=(t*speed*H)%width;
  g.globalAlpha=alpha*(1-.7*night);
  for(let x=shift-width;x<W;x+=width)g.drawImage(cloud.canvas,x,y*H,width+1,H*scale);
  g.globalAlpha=1
 }
 mist(.13,.24,.63,.006);mist(.28,.16,.48,.003);
 g=land;g.clearRect(0,0,W,H);
 for(let i=0;i<4;i++){
  g.drawImage(rocks[i],Math.round(X*H*(.014+i*.017)),Math.round(Y*H*.034));
  if(i===1)mist(.57+Y*.034,.155,.48,.004);
  if(i<3)mist(.49+i*.043+Y*.025,.135,.68-i*.14,.009+i*.004)
 }
 g.globalCompositeOperation='source-atop';g.fillStyle='rgba(98,175,203,'+day*.13+')';g.fillRect(0,0,W,H);
 g.fillStyle='rgba(5,19,45,'+night*.61+')';g.fillRect(0,0,W,H);g.globalCompositeOperation='source-over';
 g=scene;g.drawImage(land.canvas,0,0);
 const waterline=floor((.689+.034*Y)*H);
 water.drawImage(g.canvas,0,0);
 const bx=Math.round(X*.102*H),by=Math.round(Y*.061*H);
 g.drawImage(bank,bx,by);
 for(let i=0;i<4;i++){
  const x=((t*.029+i*.034)%(W/H+.45)-.15)*H,y=(.404+.018*sin(i*5)+.012*sin(t*.7+i))*H,s=H*(.005+i*.0008);
  g.strokeStyle='#142731';g.lineWidth=1.4;g.beginPath();g.moveTo(x-s,y+s*.56*sin(4*t+i));g.lineTo(x,y);g.lineTo(x+s,y+s*.56*sin(4*t+i));g.stroke()
 }
 const off=(W-w)/2;
 ctx.drawImage(g.canvas,-off,0);
 for(let j=waterline;j<h;j++){
  const d=(j-waterline)/H;
  let shift=(1+36*d)*(sin(j*2.42+t*1.7)+.55*sin(j*.41-t*2.3)+.5*sin(t-j*.21));
  let sy=floor(waterline-d*H*.99+shift*.92);
  ctx.drawImage(water.canvas,off+shift,sy,w,1,0,j,w,1);
  if(j>=.831*H+by) ctx.drawImage(bank,off+shift-bx,floor(1.662*H+by-j+shift*.35),w,1,0,j,w,1);
 }
 const lake=ctx.createLinearGradient(0,waterline,0,h);
 lake.addColorStop(0,'#42748052');lake.addColorStop(1,'#092e3fe0');
 ctx.fillStyle=lake;ctx.fillRect(0,waterline,w,h-waterline);
 ctx.drawImage(bank,bx-off,by);
 for(let i=0;i<900;i++){
  const f=table[2000+i]+.5,x=w*(.5+table[3000+i])+.014*H*sin(t+i),y=waterline+f*(h-waterline);
  const shine=abs(x-px+off)<(.009+f*.103)*H;
  ctx.fillStyle=shine?'#ffe6ad':'#a3c7c9';ctx.globalAlpha=(shine?.68*(1-day*.6)*(1-night):.21)*(.5+.5*sin(i+t*2.4));
  ctx.fillRect(x,y,2+f*H*.026,1)
 }
 ctx.globalAlpha=1;
 events=events.filter(e=>clock-e.t<2.4);
 for(let e of events){
  for(let k=0;k<3;k++){
   let f=(clock-e.t-k*.23)/1.92;if(f<=0||f>=1)continue;
   ctx.strokeStyle='rgba(245,239,203,'+(.65*(1-f))+')';ctx.beginPath();ctx.ellipse(e.x,e.y,H*.13*Math.sqrt(f),H*.024*Math.sqrt(f),0,0,7);ctx.stroke()
  }
 }
 if(night>.001){
  ctx.fillStyle='rgba(4,15,39,'+night*.29+')';ctx.fillRect(0,0,w,h);
  const x=w*.5+min(w*.29,.41*H)+bx,y=.806*H+by;
  ctx.fillStyle='rgba(255,189,94,'+night+')';ctx.shadowColor='#ff9e36';ctx.shadowBlur=7;
  for(let p of [-.36,-.1,.36])ctx.fillRect(x+p*H*.049,y-.34*H*.049,H*.0055,H*.0074);
  ctx.shadowBlur=0
 }
}

const hint=document.querySelector('#hint');
const hide=()=>hint.style.opacity=0;
setTimeout(hide,6300);
view.onpointerdown=e=>{view.setPointerCapture(e.pointerId);press={x:e.clientX,y:e.clientY,a:tx,b:ty};hide()};
view.onpointermove=e=>{
 if(!press)return;
 tx=clamp(press.a+3*(e.clientX-press.x)/innerHeight,-1,1);
 ty=clamp(press.b+3*(e.clientY-press.y)/innerHeight,-1,1)
};
view.onpointerup=e=>{
 if(press&&Math.hypot(e.clientX-press.x,e.clientY-press.y)<7){
  const x=e.clientX*w/innerWidth,y=e.clientY*h/innerHeight;
  if(y>(.691+.034*Y)*h)events.push({x,y,t:clock});
  else{tx=clamp((x/w-.5)*-2,-1,1);ty=clamp((y/h-.5)*-2,-1,1)}
 }
 press=null
};
view.onpointercancel=()=>press=null;
document.querySelector('#reset').onclick=()=>{tx=ty=0};
window.onkeydown=e=>{
 if(e.key.startsWith('Arrow')){
  e.preventDefault();tx=clamp(tx+.24*((e.key==='ArrowLeft')-(e.key==='ArrowRight')),-1,1);
  ty=clamp(ty+.24*((e.key==='ArrowUp')-(e.key==='ArrowDown')),-1,1)
 }
 if(e.key==='Escape')tx=ty=0
};
const lights=document.querySelectorAll('nav button');
lights.forEach((btn,i)=>btn.onclick=()=>{
 mode=i;lights.forEach((b,k)=>b.setAttribute('aria-pressed',k===i));document.querySelector('#time').textContent=btn.title;hide()
});
let ac,gain,on=false;
const sound=document.querySelector('#sound');
sound.onclick=()=>{
 if(!ac){
  ac=new AudioContext();gain=ac.createGain();gain.gain.value=0;gain.connect(ac.destination);
  const buf=ac.createBuffer(2,ac.sampleRate*7,ac.sampleRate);
  for(let k=0;k<2;k++){let data=buf.getChannelData(k);for(let i=0;i<data.length;i++)data[i]=Math.random()*2-1}
  for(let i=0;i<2;i++){
   const src=ac.createBufferSource(),filter=ac.createBiquadFilter(),osc=ac.createOscillator(),amount=ac.createGain();
   src.buffer=buf;src.loop=true;filter.type=i?'bandpass':'lowpass';filter.frequency.value=i?880:270;
   osc.frequency.value=i?.17:.061;amount.gain.value=i?300:120;osc.connect(amount).connect(filter.frequency);osc.start();
   const level=ac.createGain();level.gain.value=i?.11:1;
   src.connect(filter).connect(level).connect(gain);src.start(0,i*2)
  }
 }
 ac.resume();on=!on;gain.gain.setTargetAtTime(on?.33:0,ac.currentTime,.25);sound.setAttribute('aria-pressed',on)
};
let last=0,resize;
function frame(ms){
 requestAnimationFrame(frame);
 if(ms-last<1000/42)return;
 const dt=min(.08,(ms-last)/1000);last=ms;clock+=dt;
 const a=reduced?1:1-exp(-dt*7),b=reduced?1:1-exp(-dt*2.6);
 X=mix(X,tx,a);Y=mix(Y,ty,a);day=mix(day,Number(mode===0),b);night=mix(night,Number(mode===2),b);
 paint(clock)
}
window.addEventListener('resize',()=>{clearTimeout(resize);resize=setTimeout(setup,180)});
setup();requestAnimationFrame(frame);
