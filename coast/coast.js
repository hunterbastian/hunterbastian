import { coast, accelerate } from './shore.js';

(() => {
  const $=id=>document.getElementById(id);
  const root=document.querySelector('main');
  let beach=$('beach');
  const sky=$('sky'), ink=sky.getContext('2d'), ground=$('ground');
  const air=$('air'), birds=air.getContext('2d');
  const sound=$('sound'), levels=[...sound.querySelectorAll('i')];
  const lights=[...$('light').querySelectorAll('button')];
  const motion=$('motion'), tilt=$('tilt');
  const reduce=matchMedia('(prefers-reduced-motion: reduce)');
  const tau=2*Math.PI;
  const clamp=(x,min,max)=>Math.min(max,Math.max(min,x));
  let paused=reduce.matches, daylight=0, scene, renderer, surface, pixels;
  let width, height, padX, padY, w, h, pointer=null, idle, conceal, message;
  let clock=0, last=0, frameId=0, nextFrame=0, nextSound=0;
  const drops=[];
  function status(text) {
    $('status').textContent=text;
    clearTimeout(message);
    message=setTimeout(()=>{$('status').textContent='';},1800);
  }
  function reveal() {
    clearTimeout(idle);
    clearTimeout(conceal);
    root.classList.remove('idle','concealed');
    if(!paused && !pointer) idle=setTimeout(hide,4800);
  }
  function hide() {
    if(root.querySelector('button:focus-visible') || pointer) return;
    root.classList.add('idle');
    // Keep visible targets clickable through the fade.
    clearTimeout(conceal);
    conceal=setTimeout(()=>root.classList.add('concealed'),reduce.matches?0:660);
  }
  function request() {
    if(!frameId && !document.hidden) frameId=requestAnimationFrame(tick);
  }

  // A perspective projection of the beach plane, with a second plane for the birds.
  // The browser inverts the same matrix for the pointer's local offsetX/offsetY.
  const camera={x:0,y:0,toX:0,toY:0};
  function project() {
    const {x,y}=camera;
    const focal=Math.max(w,h);
    const dx=-.135*x/focal, dy=-.175*y/focal;
    const scale=1-.075*y;
    function matrix(layer,altitude) {
      const tx=(.055+altitude)*x*w;
      const ty=(.068+altitude)*y*h;
      layer.style.transform='matrix3d(1,0,0,'+dx+',0,'+scale+',0,'+dy+',0,0,1,0,'+tx+','+ty+',0,1)';
    }
    matrix(ground,0);
    matrix(air,.037);
  }
  function aim(x,y) {
    camera.toX=clamp(x,-1,1);
    camera.toY=clamp(y,-1,1);
    const angled=!!(camera.toX || camera.toY);
    if(angled!==tilt.classList.contains('changed')) {
      tilt.classList.toggle('changed',angled);
      tilt.setAttribute('aria-label',angled?'Reset view':'Tilt view');
      tilt.title=angled?'Reset view (R)':'Drag the scene or use the arrow keys to tilt';
    }
    if(reduce.matches) {
      camera.x=camera.toX; camera.y=camera.toY;
      project();
    } else request();
  }
  function moveCamera(dt) {
    const dx=camera.toX-camera.x, dy=camera.toY-camera.y;
    if(!dx && !dy) return false;
    const a=reduce.matches || Math.abs(dx)+Math.abs(dy)<.0007
      ? 1 : 1-Math.exp(-dt/(pointer?.dragging ? .046 : .125));
    camera.x+=dx*a;
    camera.y+=dy*a;
    project();
    return a<1;
  }
  function useSoftware() {
    const canvas=document.createElement('canvas');
    canvas.id='beach';
    canvas.setAttribute('aria-hidden','true');
    beach.replaceWith(canvas);
    beach=canvas;
    renderer=null;
    surface=canvas.getContext('2d',{alpha:false});
  }
  try {
    const gl=beach.getContext('webgl2',{alpha:false,antialias:false,depth:false,preserveDrawingBuffer:false});
    if (!gl) useSoftware();
    else {
      renderer=accelerate(gl);
      beach.addEventListener('webglcontextlost',event=>{
        event.preventDefault();
        useSoftware();
        resize();
      },{once:true});
    }
  } catch(error) {
    console.warn('Using canvas renderer',error);
    useSoftware();
  }
  function resize() {
    w=Math.max(1,root.clientWidth);
    h=Math.max(1,root.clientHeight);
    const k=Math.min(renderer?1:.78,Math.sqrt((renderer?490000:110000)/(w*h)),
      (renderer?840:510)/h,1440/w);
    const vw=Math.max(2,Math.round(w*k)), vh=Math.max(2,Math.round(h*k));
    padX=Math.ceil(vw*.18);
    padY=Math.ceil(vh*.26);
    width=vw+2*padX;
    height=vh+2*padY;
    for(const plane of [ground,air]) {
      plane.style.width=width/vw*w+'px';
      plane.style.height=height/vh*h+'px';
      plane.style.left= -padX/vw*w+'px';
      plane.style.top= -padY/vh*h+'px';
    }
    beach.width=sky.width=air.width=width;
    beach.height=sky.height=air.height=height;
    scene=coast(width,height,padX,padY);
    if(renderer) {
      try {renderer.resize(scene);}
      catch(error) {
        console.warn('Using canvas renderer',error);
        useSoftware(); resize(); return;
      }
    } else pixels=surface.createImageData(width,height);
    drops.length=0;
    project();
    water();
    overlay(performance.now());
  }
  // Gulls glide between short bursts of wingbeats. Their shadows skim the water.
  function gull(x,y,theta,size,flap,shade) {
    const ctx=shade?ink:birds;
    const wing=6.8-Math.max(0,-flap)*1.65;
    const elbow=1.4+flap*.95;
    ctx.save();
    ctx.translate(x,y); ctx.rotate(theta); ctx.scale(size,size);
    ctx.lineJoin='round'; ctx.lineCap='round';
    ctx.strokeStyle=shade?'#101a22':'#f9f4da';
    ctx.fillStyle=shade?'#101a22':'#fffae5';
    for(const side of [-1,1]) {
      ctx.lineWidth=1.48;
      ctx.beginPath(); ctx.moveTo(-.4,0);
      ctx.quadraticCurveTo(elbow,side*2.7,elbow-.45,side*4);
      ctx.lineTo(-.78+flap,side*wing);
      ctx.stroke();
      if(!shade) {
        ctx.strokeStyle='#36404a'; ctx.lineWidth=.97;
        ctx.beginPath(); ctx.moveTo(-.78+flap,side*wing);
        ctx.lineTo(-2.2+flap,side*(wing+.83));
        ctx.stroke(); ctx.strokeStyle='#f9f4da';
      }
    }
    ctx.beginPath(); ctx.ellipse(.08,0,2.85,.91,0,0,tau); ctx.fill();
    ctx.restore();
  }
  function flock() {
    const scale=1/scene.scale;
    for(let i=0;i<3;i++) {
      const t=clock-i*.92;
      const phase=(t/(22+width/height*7)+.358+1)%1;
      const x=(width+160*scale)*phase-80*scale;
      const y=height*(.456-.334*phase+.023*Math.sin(t*.44)+[0,.022,-.055][i]);
      const theta=-.68+.36*Math.cos(t*.44);
      const flap=Math.sin(t*8+i*1.66)*Math.pow(.5+.5*Math.sin(t*1.45+i),3);
      const size=(1.21-.117*i)*scale;
      ink.globalAlpha=.23;
      gull(x+13*scale,y+39*scale,theta,size*.91,flap,true);
      birds.globalAlpha=.97;
      gull(x,y,theta,size,flap,false);
    }
    birds.globalAlpha=ink.globalAlpha=1;
  }

  // Impulses start on contact. A smaller wake follows a moving finger.
  function touch(event,weight=1) {
    if(reduce.matches && paused) return;
    const x=event.offsetX*width/sky.clientWidth;
    const y=event.offsetY*height/sky.clientHeight;
    const i=clamp(Math.round(x),0,width-1);
    const water=y*scene.scale<scene.front[i];
    drops.push({x,y,start:performance.now(),water,weight,seed:Math.random()*tau});
    if(drops.length>20) drops.shift();
    request();
  }
  function rings(now) {
    const u=1/scene.scale;
    for(let k=drops.length-1;k>=0;k--) {
      const {x,y,start,water,weight,seed}=drops[k];
      const age=Math.max(0,(now-start)/1000);
      const life=water?1.95*weight+.38:1.08;
      if(age>=life) {drops.splice(k,1); continue;}
      const fade=(1-age/life)**2;
      if(water) {
        // Changes in surface slope form a bright rim and a soft shadow behind it.
        for(let j=0;j<(weight===1?3:1);j++) {
          const t=age-j*.14;
          if(t<0) continue;
          const r=(3+weight*75*(1-Math.exp(-1.02*t)))*u;
          const a=weight*fade*(1-j*.21)*Math.min(1,t*26+.3);
          ink.beginPath();
          ink.ellipse(x+t*2*u,y+t*4*u,r,r*.7,-.14,0,tau);
          ink.lineWidth=Math.max(1,(4-2*age/life)*u);
          ink.globalAlpha=.27*a;
          ink.strokeStyle='#24343b';
          ink.stroke();
          ink.beginPath();
          ink.ellipse(x+t*2*u,y+t*4*u,r+.9*u,r*.7+.85*u,-.14,0,tau);
          ink.strokeStyle='#fffbea';
          ink.lineWidth=Math.max(.7,1.4*u);
          ink.globalAlpha=.78*a;
          ink.stroke();
        }
      }
      const grains=water?11:23;
      const hang=water ? .37 : .47;
      if(water && age>hang) continue;
      for(let j=0;j<grains*weight;j++) {
        const angle=seed+j*2.4;
        const travel=(water?14:21)*(.36+((j*13)%17)/21)*weight;
        const t=Math.min(1,age/(hang*(.62+.38*(j%5)/4)));
        const r=(1+travel*t*(2-t))*u;
        const lift=(water?9:6)*weight*4*t*(1-t)*u;
        const px=x+Math.cos(angle)*r, py=y+Math.sin(angle)*r*.61-lift;
        ink.globalAlpha=fade*(water?(1-t*t):.82)*weight;
        ink.fillStyle=water?'#fffbe4':j%3?'#735237':'#fff5d9';
        ink.beginPath(); ink.arc(px,py,Math.max(.55,u*(.62+.27*(j%3))),0,tau); ink.fill();
      }
    }
    ink.globalAlpha=1;
  }
  function water() {
    if(renderer) renderer.draw(scene,clock);
    else {
      new Uint32Array(pixels.data.buffer).set(scene.frame(clock));
      surface.putImageData(pixels,0,0);
    }
  }
  function overlay(time) {
    ink.clearRect(0,0,width,height);
    birds.clearRect(0,0,width,height);
    rings(time);
    flock();
  }
  function tick(time) {
    frameId=0;
    if(document.hidden) return;
    const dt=last ? clamp((time-last)*.001,.001,.25) : 1/60;
    last=time;
    const moving=moveCamera(dt);
    if(!paused) {
      clock+=Math.min(.08,dt);
      // Give the controls, gulls and touch response every display frame, even on
      // devices which need to draw the surf at a lower rate.
      if(time>=nextFrame-1) {
        water();
        nextFrame=time+(renderer?1000/30:50);
      }
      if(time>=nextSound) {wash(); nextSound=time+70;}
    }
    if(!paused || drops.length) overlay(time);
    if(!paused || moving || drops.length) request();
    else last=0;
  }
  function playback() {
    cancelAnimationFrame(frameId);
    frameId=last=nextFrame=0;
    motion.classList.toggle('changed',paused);
    motion.title=paused?'Play':'Pause';
    motion.setAttribute('aria-label',motion.title);
    if(audio) volume();
    request();
    reveal();
  }
  // Sound is synthesized on demand. Slow, overlapping low and high wash layers.
  let audio, gain, audible=false;
  const layers=[];
  function prepareAudio() {
    const Context=window.AudioContext||window.webkitAudioContext;
    audio=new Context();
    gain=audio.createGain();
    gain.gain.value=0;
    gain.connect(audio.destination);
    for (const [hz,pan] of [[260,0],[1050,-.45],[2300,.52]]) {
      const noise=audio.createBuffer(1,audio.sampleRate*7,audio.sampleRate);
      const channel=noise.getChannelData(0);
      for(let i=0;i<channel.length;i++) channel[i]=Math.random()*2-1;
      const source=audio.createBufferSource();
      source.buffer=noise; source.loop=true;
      const filter=audio.createBiquadFilter();
      filter.type='lowpass'; filter.frequency.value=hz; filter.Q.value=-4;
      const level=audio.createGain();
      const out=audio.createStereoPanner?audio.createStereoPanner():audio.createGain();
      if(out.pan) out.pan.value=pan;
      source.connect(filter).connect(level).connect(out).connect(gain);
      source.start();
      layers.push({level,filter,hz});
    }
  }
  function wash() {
    if(!audio || !audible) return;
    if(!reduce.matches) levels.forEach((bar,i)=>{
      bar.style.transform='scaleY('+(.26+.72*Math.abs(Math.sin(clock*(3.4+i*.57)+i)))+')';
    });
    layers.forEach(({level,filter,hz},i)=>{
      const swash=.5+.5*Math.cos(tau*(clock/8.8+.25-i*.095));
      const swell=.5+.5*Math.sin(clock*.67+i*.66);
      level.gain.setTargetAtTime([.43,.10,.028][i]+[.26,.21,.095][i]*swash,audio.currentTime,.32);
      filter.frequency.setTargetAtTime(hz*(.65+.45*swash+.31*swell),audio.currentTime,.28);
    });
  }
  function volume() {
    const active=audible && !document.hidden && !paused;
    gain.gain.setTargetAtTime(active ? .57 : 0,audio.currentTime,active ? .3 : .09);
    if(active) wash();
    else levels.forEach(bar=>bar.style.removeProperty('transform'));
  }
  sound.onclick=async()=>{
    try {
      if(!audio) prepareAudio();
      await audio.resume();
      audible=!audible;
      if(audible && paused && !reduce.matches) {paused=false; playback();}
      volume();
      sound.setAttribute('aria-pressed',String(audible));
      sound.title=audible?'Mute surf sound (M)':'Turn on surf sound (M)';
      if(audible && paused) status('Press play to hear the surf');
    } catch {status('Audio is unavailable in this browser');}
  };
  function setLight(index) {
    daylight=index;
    root.dataset.light=String(index);
    lights.forEach((button,i)=>button.setAttribute('aria-pressed',String(i===index)));
  }
  lights.forEach((button,i)=>button.onclick=()=>setLight(i));
  motion.onclick=()=>{paused=!paused; playback();};
  tilt.onclick=()=>{
    if(camera.toX || camera.toY) aim(0,0);
    else aim(.38,.85);
  };
  // Keep a short press visible even when a touch begins and ends in one frame.
  for(const button of root.querySelectorAll('button')) {
    let release;
    button.addEventListener('click',()=>{
      clearTimeout(release);
      button.classList.add('pressed');
      release=setTimeout(()=>button.classList.remove('pressed'),105);
      reveal();
    });
  }
  function drag(e) {
    if(!pointer || pointer.id!==e.pointerId) return;
    const dx=e.clientX-pointer.x, dy=e.clientY-pointer.y;
    if(!pointer.dragging && Math.hypot(dx,dy)<6) return;
    pointer.dragging=true;
    root.classList.add('dragging');
    aim(pointer.baseX+dx/clamp(w*.33,100,290),pointer.baseY+dy/clamp(h*.28,88,235));
    if(Math.hypot(e.clientX-pointer.prevX,e.clientY-pointer.prevY)>=32) {
      pointer.prevX=e.clientX; pointer.prevY=e.clientY;
      touch(e,.39);
    }
  }
  sky.onpointerdown=e=>{
    if(!e.isPrimary || e.button!==0) return;
    pointer={id:e.pointerId,x:e.clientX,y:e.clientY,prevX:e.clientX,prevY:e.clientY,
      baseX:camera.x,baseY:camera.y,dragging:false};
    sky.setPointerCapture(e.pointerId);
    touch(e);
  };
  sky.onpointermove=drag;
  sky.onlostpointercapture=sky.onpointercancel=sky.onpointerup=e=>{
    if(pointer?.id!==e.pointerId) return;
    if(e.type==='pointerup') drag(e);
    pointer=null;
    root.classList.remove('dragging');
    reveal();
  };
  document.addEventListener('pointermove',e=>{if(!pointer && e.pointerType==='mouse') reveal();},{passive:true});
  document.addEventListener('pointerdown',reveal,{passive:true});
  document.addEventListener('focusin',reveal);
  document.addEventListener('keydown',e=>{
    if(e.altKey || e.ctrlKey || e.metaKey) return;
    reveal();
    const arrow={ArrowUp:[0,-1],ArrowDown:[0,1],ArrowLeft:[-1,0],ArrowRight:[1,0]}[e.key];
    if(Array.isArray(arrow)) {
      e.preventDefault();
      aim(Math.round(camera.toX*5+arrow[0])/5,Math.round(camera.toY*5+arrow[1])/5);
      return;
    }
    if(e.repeat) return;
    if(e.key===' ' && e.target.tagName!=='BUTTON') {e.preventDefault(); motion.click();}
    if(e.key.toLowerCase()==='m') sound.click();
    if(e.key.toLowerCase()==='l') lights[(daylight+1)%3].click();
    if(e.key.toLowerCase()==='r') aim(0,0);
    if(e.key==='Escape') {document.activeElement.blur(); hide();}
  });
  document.addEventListener('visibilitychange',playback);
  reduce.addEventListener('change',e=>{paused=e.matches; playback();});
  let pending;
  window.addEventListener('resize',()=>{
    clearTimeout(pending);
    pending=setTimeout(()=>{ if(root.clientWidth!==w || root.clientHeight!==h) resize(); },130);
  });
  resize();
  playback();
})();
