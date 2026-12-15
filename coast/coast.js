(() => {
  'use strict';
  const $=id=>document.getElementById(id);
  const root=document.querySelector('main');
  let beach=$('beach');
  const sky=$('sky'), ink=sky.getContext('2d');
  const sound=$('sound'), light=$('light'), motion=$('motion');
  const reduce=matchMedia('(prefers-reduced-motion: reduce)');
  let paused=reduce.matches, daylight=0, scene, renderer, surface, pixels;
  let clock=0, last=0, request=0, idle, message;
  const tau=Math.PI*2;
  const disturbances=[];
  let width=1, height=1;
  function status(text) {
    $('status').textContent=text;
    clearTimeout(message);
    message=setTimeout(()=>{$('status').textContent='';},1500);
  }
  function reveal() {
    clearTimeout(idle);
    root.classList.remove('idle');
    if(!paused) idle=setTimeout(()=>root.classList.add('idle'),4300);
  }
  function label(button,name) {
    button.title=name;
    button.setAttribute('aria-label',name);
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
    const {clientWidth:w,clientHeight:h}=root;
    const area=renderer?660000:152000;
    const k=Math.min(renderer?1:.72,Math.sqrt(area/Math.max(1,w*h)),(renderer?840:530)/Math.max(1,h),1440/Math.max(1,w));
    width=Math.max(2,Math.round(w*k)); height=Math.max(2,Math.round(h*k));
    beach.width=sky.width=width;
    beach.height=sky.height=height;
    scene=coast(width,height);
    if (renderer) {
      try { renderer.resize(scene); }
      catch(error) {
        console.warn('Using canvas renderer',error);
        useSoftware(); resize(); return;
      }
    } else pixels=surface.createImageData(width,height);
    disturbances.length=0;
    draw();
  }

  // Gulls glide between short bursts of wingbeats. Their shadows skim the water.
  function gull(x,y,theta,size,flap,shade) {
    const wing=6.8-Math.max(0,-flap)*1.65;
    const elbow=1.4+flap*.95;
    ink.save();
    ink.translate(x,y); ink.rotate(theta); ink.scale(size,size);
    ink.lineJoin='round'; ink.lineCap='round';
    ink.strokeStyle=shade?'#101a22':'#f9f4da';
    ink.fillStyle=shade?'#101a22':'#fffae5';
    for(const side of [-1,1]) {
      ink.lineWidth=1.48;
      ink.beginPath(); ink.moveTo(-.4,0);
      ink.quadraticCurveTo(elbow,side*2.7,elbow-.45,side*4);
      ink.lineTo(-.78+flap,side*wing);
      ink.stroke();
      if(!shade) {
        ink.strokeStyle='#36404a'; ink.lineWidth=.97;
        ink.beginPath(); ink.moveTo(-.78+flap,side*wing);
        ink.lineTo(-2.2+flap,side*(wing+.83));
        ink.stroke(); ink.strokeStyle='#f9f4da';
      }
    }
    ink.beginPath(); ink.ellipse(.08,0,2.85,.91,0,0,tau); ink.fill();
    ink.restore();
  }
  function flock() {
    const scale=height/640;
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
      ink.globalAlpha=.97;
      gull(x,y,theta,size,flap,false);
    }
    ink.globalAlpha=1;
  }
  function touch(nx,ny) {
    const x=Math.floor(nx*width), y=Math.floor(ny*height);
    const water=y<scene.front[Math.max(0,Math.min(width-1,x))]*height/640;
    disturbances.push({x,y,start:clock,water});
    if(disturbances.length>12) disturbances.shift();
    if(paused) draw();
  }
  function rings() {
    const u=height/640;
    for(let k=disturbances.length-1;k>=0;k--) {
      const {x,y,start,water}=disturbances[k];
      const t=clock-start;
      if(t>2.9) { disturbances.splice(k,1); continue; }
      if(water) {
        for(let j=0;j<3;j++) {
          const a=t-j*.16;
          if(a<0 || a>=2.15) continue;
          const r=(3+33*Math.pow(a,.76))*u;
          ink.beginPath(); ink.ellipse(x+a*1.7*u,y+3*a*u,r,r*.69,-.14,0,tau);
          ink.globalAlpha=(1-a/2.15)**2*.61;
          ink.lineWidth=Math.max(.9,u*1.25);
          ink.strokeStyle='#fff9d9'; ink.stroke();
        }
      } else {
        for(let j=0;j<22;j++) {
          const a=tau*1.62*j, d=u*(3+((j*17)%18))*(1-Math.exp(-(t+.075)*3));
          const px=x+Math.cos(a)*d, py=y+.62*Math.sin(a)*d-u*8*Math.sin(Math.min(1,t*2.2)*Math.PI);
          ink.globalAlpha=.8*Math.max(0,1-t/1.5);
          ink.fillStyle=j%3?'#75563c':'#fff3cb';
          ink.fillRect(Math.round(px),Math.round(py),u+1,u+1);
        }
      }
    }
    ink.globalAlpha=1;
  }
  function draw() {
    if(renderer) renderer.draw(scene,clock);
    else {
      const data=scene.frame(clock);
      new Uint32Array(pixels.data.buffer).set(data);
      surface.putImageData(pixels,0,0);
    }
    ink.clearRect(0,0,width,height);
    rings();
    flock();
  }
  function tick(time) {
    request=0;
    if (paused || document.hidden) return;
    const elapsed=time-last;
    if(elapsed>=(renderer?30:48)) {
      if(last) clock+=Math.min(.1,elapsed/1000);
      last=time;
      draw(); wash();
    }
    request=requestAnimationFrame(tick);
  }
  function playback() {
    cancelAnimationFrame(request);
    last=0;
    root.classList.toggle('frozen',paused);
    label(motion,paused?'Play':'Pause');
    if(!paused && !document.hidden) request=requestAnimationFrame(tick);
    if(audio) volume();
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
    wash();
  }
  sound.onclick=async()=>{
    try {
      if(!audio) prepareAudio();
      await audio.resume();
      audible=!audible;
      if(audible && paused) {paused=false; playback();}
      volume();
      sound.setAttribute('aria-pressed',String(audible));
      label(sound,audible?'Mute surf sounds':'Turn on surf sounds');
      reveal();
    } catch { status('Audio is unavailable in this browser'); }
  };
  light.onclick=()=>{
    daylight=(daylight+1)%3;
    root.dataset.light=daylight;
    label(light,'Change light to '+['sunset','moonlight','daylight'][daylight]);
    reveal();
  };
  motion.onclick=()=>{ paused=!paused; playback(); };
  let prevX=-100,prevY=-100,drag=false;
  function tap(e) {
    const rect=sky.getBoundingClientRect();
    prevX=e.clientX; prevY=e.clientY;
    touch((prevX-rect.left)/rect.width,(prevY-rect.top)/rect.height);
  }
  sky.onpointerdown=e=>{
    if(!e.isPrimary||e.button!==0) return;
    drag=true; sky.setPointerCapture(e.pointerId); tap(e);
  };
  sky.onpointermove=e=>{
    if(drag&&e.isPrimary&&Math.hypot(e.clientX-prevX,e.clientY-prevY)>26) tap(e);
  };
  sky.onlostpointercapture=sky.onpointercancel=sky.onpointerup=()=>{drag=false;};
  document.addEventListener('pointermove',reveal,{passive:true});
  document.addEventListener('pointerdown',reveal,{passive:true});
  document.addEventListener('keydown',e=>{
    if(e.altKey||e.ctrlKey||e.metaKey||e.repeat) return;
    reveal();
    if(e.key===' ' && e.target.tagName!=='BUTTON') { e.preventDefault(); motion.click(); }
    if(e.key.toLowerCase()==='m') sound.click();
    if(e.key.toLowerCase()==='l') light.click();
    if(e.key==='Escape') { document.activeElement.blur(); root.classList.add('idle'); }
  });
  document.addEventListener('visibilitychange',playback);
  reduce.addEventListener('change',e=>{paused=e.matches; playback();});
  let pending;
  window.addEventListener('resize',()=>{
    clearTimeout(pending); pending=setTimeout(resize,160);
  });
  resize();
  playback();
})();
