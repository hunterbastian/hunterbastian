// Coast | A small software renderer. Coordinates and noise scales use a 640-unit high view.
export function coast(w, h, padX=0, padY=0) {
  const { sin, cos, abs, min, max, floor, sqrt, PI } = Math;
  // Extend the world on all sides so pitch and yaw never expose the canvas edges.
  const scale = 640 / (h-2*padY), span = w-2*padX;
  const top = padY*scale;
  const count = w * h, period = 8.8;
  const buf = new Uint32Array(count);
  const sand = new Uint32Array(count), grass = new Uint32Array(count);
  const salt = new Float32Array(count);
  const shore = new Float32Array(w), dunes = new Float32Array(w);
  const front = new Float32Array(w), crest = new Float32Array(w);
  const line = new Float32Array(w), wet = new Float32Array(w);
  let seed = 0x51ce;
  function rand() {
    seed ^= seed << 13; seed ^= seed >>> 17; seed ^= seed << 5;
    return (seed >>> 0) / 4294967296;
  }
  const sat = v => min(1, max(0, v));
  const mix = (a,b,f) => a + (b-a)*f;
  function smooth(a,b,v) {
    const t = sat((v-a)/(b-a));
    return t*t*(3-2*t);
  }
  function rgb(r,g,b) {
    return 0xff000000 | (min(255,max(0,b))<<16) | (min(255,max(0,g))<<8) | min(255,max(0,r));
  }
  function blend(a,b,t) {
    return rgb(mix(a&255,b&255,t), mix(a>>8&255,b>>8&255,t), mix(a>>16&255,b>>16&255,t));
  }
  function tint(a,v) {
    return rgb((a&255)+v, (a>>8&255)+v, (a>>16&255)+v);
  }
  const noise = new Float32Array(512*512);
  for (let i=0;i<noise.length;i++) noise[i] = rand()*2-1;
  function wave(x,y) {
    const ix = floor(x), iy = floor(y);
    let a=x-ix, b=y-iy;
    a*=a*(3-2*a); b*=b*(3-2*b);
    const r=(iy&511)<<9, s=((iy+1)&511)<<9, j=ix&511, k=(ix+1)&511;
    return mix(mix(noise[r+j],noise[r+k],a),mix(noise[s+j],noise[s+k],a),b);
  }
  // The tile stores several scales of turbulence for the surf. Drift is subpixel.
  const tile = new Float32Array(512*512);
  for (let y=0; y<512; ++y) for (let x=0; x<512; ++x) {
    let n=0, a=.54;
    for (let f=16; f<=512; f*=2) {
      const u=x*f/512, v=y*f/512;
      const top=f-2, i=31*f;
      const b=smooth(top,f,u), c=smooth(top,f,v);
      const r=mix(wave(u+i,v),wave(u+i-f,v),b);
      n += a * mix(r,c?mix(wave(u+i,v-f),wave(u+i-f,v-f),b):r,c);
      a*=.72;
    }
    tile[(y<<9)+x] = n;
  }
  function sea(x,y) {
    const ix=floor(x), iy=floor(y), fx=x-ix, fy=y-iy;
    const r=(iy&511)<<9, s=((iy+1)&511)<<9, j=ix&511, k=(ix+1)&511;
    return mix(mix(tile[r+j],tile[r+k],fx),mix(tile[s+j],tile[s+k],fx),fy);
  }
  function spot(layer,x,y,color,alpha=1) {
    x=Math.round(x); y=Math.round(y);
    if (x<0 || y<0 || x>=w || y>=h) return;
    const i=y*w+x;
    layer[i] = alpha===1 || !layer[i] ? color : blend(layer[i],color,alpha);
  }
  // The wave train is straighter than the coves and low dunes on the dry beach.
  for (let i=0;i<w;i++) {
    const x=(i-padX)*scale, u=(i-padX)/span-.5;
    line[i] = top + 455 - 273*u + 10*sin(x*.018+1.6)+8*wave(x/138,38);
    shore[i] = line[i] - 63*u + 17*wave(x/60,6) + 5*wave(x/22,4) + 2.5*wave(x/10,3);
    dunes[i] = max(shore[i]+74, top + 593 - u*360 + 25*wave(x/110,80) + 18*wave(x/50,51));
  }
  // Dry sand, a strip of damp sand and fragments of shell along the high water mark.
  for (let j=0;j<h;j++) for (let i=0;i<w;i++) {
    const p=i+j*w, x=i*scale, y=j*scale;
    salt[p] = rand()-.5;
    const d=y-shore[i];
    if (d < -112) continue;
    const grain = salt[p]*10 + 4*sea(x*1.1,y*2.7) + 8*sea(x*.29,y*.4);
    const edge=sea(x*.65,y*.82);
    const z=d+edge*9+sea(x*3,y*3)*2.5;
    const bright = smooth(10,20,z)*.86 + .14*smooth(14,37,z);
    const a = 5*wave(x/68,y/36) + grain;
    let color=blend(rgb(153,122,103),rgb(236,197,170),min(1,bright));
    color=tint(color, a - 23*smooth(27,-54,z) - 7*smooth(58,120,d));
    const pock = smooth(5,21,z)*smooth(58,14,z)*sat(.34+sea(x*.32,y*.38)+.45*wave(x*.025,48));
    if (rand()<.003+pock*.44) color=tint(color,rand()<.13?28:-rand()*66);
    sand[p]=color;
  }
  for(let n=0; n<w*.41; n++) {
    const i=floor(rand()*w), x=i*scale;
    const j=Math.round((shore[i]+41+rand()*rand()*94)/scale);
    if (j>=h || sea(x*.27,j*.57)<.02) continue;
    const size = rand(), c = size<.5 ? rgb(125,95,77) : rgb(172,134,101);
    if(size>.74) spot(sand,i+1,j+1,rgb(117,80,62),.38);
    spot(sand,i,j,c,.68);
    if(size>.87) spot(sand,i-1,j,rgb(255,238,203));
  }
  // Scatter bunches from back to front. Blades overlap, with a few flowering tips.
  const dark=rgb(104,86,41), sun=rgb(220,198,124), straw=rgb(250,222,151);
  function plant(i,j,mass,size,warm) {
    const height = (5+size*8.5)*(.83+rand()*.49)/scale;
    const base=mix(0.26,0.93,rand());
    const dry=blend(rgb(130,133,79),rgb(177,145,60),warm);
    const root=blend(dark,dry,mass*.7);
    for (let b=0;b<8;b++) {
      const hh=max(2,height*(.42+rand()*.69));
      const xb=i+height*(rand()-.5)*.52, yb=j+rand()*height*.3;
      const dx=(rand()-.40)*hh*.72, lean=hh*(rand()*.26+.09);
      const tip=blend(dry,sun,rand()*.86);
      const glint=base*(.27+rand()*.88);
      const shadow=rgb(105,79,49);
      for(let t=0;t<hh*.78;t++) {
        spot(sand,xb+t*.62,yb+t*.34,shadow,.11);
      }
      for(let t=0;t<hh;t++) {
        const u=t/hh;
        const x=xb+dx*u+lean*u*u, y=yb-t;
        const color=blend(root,tip,min(1,(.24+u*.88)*glint));
        spot(grass,x,y,color);
        if (u<.5 && size>.64) spot(grass,x-1,y,tint(color,-6));
      }
      if (rand()<.06+.055*warm) {
        const x=xb+dx+lean, y=yb-hh;
        const c=rand()>.18?blend(tip,straw,rand()):rgb(243,225,186);
        spot(grass,x,y,c);
        if(hh>7) spot(grass,x+.6,y-1,c);
      }
    }
  }
  for (let j=0;j<h+18/scale;j++) {
    for(let i=0;i<w;i++) {
      const x=i*scale, y=j*scale;
      if (y<shore[i]+56 || y<dunes[i]-119) continue;
      const lumps = sea(x*.62,y*.72), patch = sea(x*.24,y*.29);
      const mass = smooth(-46,81,y-dunes[i]+94*patch+55*lumps);
      const field=mass + .25*patch+.18*lumps;
      if(j<h && field>.47) {
        const k=j*w+i;
        const moss = tint(rgb(148,133,60),18*lumps+10*patch+salt[k]*19);
        sand[k]=blend(sand[k],moss,smooth(.57,1.16,field));
      }
      const chance = (.005*sat(field+.24)+.034*sat(field*field+.23*field))*scale*scale;
      if(rand()>chance) continue;
      const heat = sat(.55+wave(x/26,y/31)*.54);
      const size = sat(rand()*.55+field*.42+.25*lumps);
      plant(i,j,sat(field),size,heat);
    }
  }
  const foam=rgb(249,245,219);
  function tide(time) {
    const cycle=time/period+.46;
    for(let i=0;i<w;i++) {
      const x=i*scale;
      const q=cycle + .16*wave(x/91+3,cycle*.53) + .063*wave(x/48,cycle*.93+16)
          + .033*wave(x/21+9,cycle*.8);
      // The previous bore spreads out, stalls and drains as the next one approaches.
      const f=q-floor(q);
      const reach=54+16*wave(x/135+29,cycle*.46);
      const run = 4*f*(1-f)*(1.27-.64*f);
      const bank=shore[i]-line[i];
      const c=line[i]-46 + .33*bank;
      const d=c + run*(reach+.67*bank);
      front[i]=d;
      wet[i]=f;
      crest[i]=c-109*(1-f);
    }
  }
  function surf(time) {
    const ax=time*2.9, ay=time*5.2;
    for(let j=0;j<h;j++) {
      const y=j*scale;
      for(let i=0,p=j*w;i<w;i++,p++) {
        const x=i*scale, edge=front[i]-y;
        if(edge < -20) {
          buf[p]=sand[p];
          continue;
        }
        const d=y-line[i], beach=shore[i]-y;
        const cut=sea(x-ax,y-ay);
        const f=wet[i];
        const foamGrain=sea(x*2.6-ax*1.6,y*3-ay*1.6);
        const runup=edge+cut*8+foamGrain*2.2;
        if(runup<0) {
          buf[p]=tint(sand[p],-12*smooth(-4,0,runup));
          continue;
        }
        const off=smooth(-45,-220,d);
        const deep=smooth(-95,-392,d);
        const depth=smooth(12,163,beach);
        const flow=sea(x*.42-ax*.71,y*.52-ay*.58);
        // Swells turn parallel to the beach as they approach shallow water.
        const bend=flow*(13+13*off)+cut*(5+4*off) + 9*off*sin(x*.037+time*.77+d*.017);
        const v=(y-crest[i]+bend+off*(.5-(i-padX)/span)*65)/109;
        const dist=(v-floor(v+.5))*109;
        const face=smooth(-4,4,dist)*smooth(28,5,dist);
        const lip=smooth(-27,0,dist)*smooth(10,-2,dist);
        const chop=sea(x*.8-ax*.64, y*2.6-ay*2.75 + flow*3);
        const swell=sea(x*.28+ax*.42, y*.61-ay*.91);
        const small=sea(x*1.8+ay*.41,y*5.8-ay*1.8+chop*4);
        const caustic=chop*.74 + small*.54 + .41*cut + .39*flow;
        const cap=sat(.48*flow+.4*chop+.36);
        const waveLight=(lip*16-face*27)*(cap+.16);
        const gleam=smooth(.39,.67,caustic)*(.3+cap)*14
          + smooth(.77,.98,caustic)*smooth(.07,.54,small)*58;
        const fleck = salt[p]*6;
        const l = fleck + (gleam+waveLight+flow*9+cut*5+chop*7+swell*16+small*5)*(.25+.75*depth);
        const red=mix(121,89,depth)-deep*18;
        const green=mix(102,105,depth)-deep*20;
        const blue=mix(90,103,depth)-deep*7;
        let color=rgb(red+l, green+l, blue+l);
        if(beach<49) color=blend(color,sand[p],.28*smooth(49,-10,beach));
        // Foam collects behind the crest, breaks up into lace and drifts back out.
        const boil = cut*.47+foamGrain*.58+small*.23+.22*flow;
        const width = max(0,1-abs(dist+4)*.053);
        const breakZone=smooth(-228,-123,d)*smooth(-28,-67,d);
        const fizz=boil+.11*swell+width*(.45+.62*breakZone) + breakZone*.42;
        let white=smooth(.96,1.08,fizz) * smooth(-12,-31,d);
        const edgeLace = 1-runup*.18 + .42*boil + .23*flow;
        const edgeWhite = smooth(.23,.49,edgeLace) * (1-smooth(.40,.92,f+cut*.3)+smooth(.86,1,f));
        white=max(white,min(1,edgeWhite));
        if(white>0) {
          const light = foamGrain*13 + small*9 + fleck - 16*sat(-dist*.13)*breakZone;
          color=blend(color,tint(foam,light),white);
        }
        buf[p]=color;
      }
    }
    // A gust bends the foreground clumps in patches. The roots stay close to the sand.
    for(let i=0;i<w;i++) {
      const x=i*scale;
      const start=max(0,floor((dunes[i]-144)/scale));
      const breeze=sin(time*1.4-x*.032)+.53*sin(time*2.7-x*.053);
      for (let j=start; j<h; j++) {
        const shift=Math.round((breeze+wave(x/36-time*.72,j*scale*.048))*.85/scale);
        const g=grass[j*w+min(w-1,max(0,i-shift))];
        if(g) buf[j*w+i]=g;
      }
    }
  }
  return {
    frame(time) { tide(time); surf(time); return buf; },
    sand, grass, tile, width:w, height:h, scale, span, padX, shore, line, dunes, front, crest, wet, tide
  };
}

// The webGL path samples the same shoreline and noise as the software renderer.
export function accelerate(gl) {
  const vs = `#version 300 es
  void main() {
    vec2 q=vec2((gl_VertexID << 1) & 2, gl_VertexID & 2);
    gl_Position=vec4(q*2.-1.,0.,1.);
  }`;
  const fs = `#version 300 es
precision highp float;
precision highp sampler2D;
uniform vec2 size;
uniform vec3 mapping;
uniform float time;
uniform sampler2D field, ground, marram, profile;
out vec4 frag;
float sea(float x,float y){
  return (texture(field,(vec2(x,y)+.5)/512.).r-.5)*3.0;
}
float ramp(float a,float b,float v) {
  float t=clamp((v-a)/(b-a),0.,1.);
  return t*t*(3.-2.*t);
}
float sat(float x) {return clamp(x,0.,1.);}
vec3 draw(vec2 pixel) {
  float scale=mapping.x;
  float i=pixel.x;
  float x=i*scale, y=pixel.y*scale;
  ivec2 p=ivec2(pixel);
  vec3 sand=texelFetch(ground,p,0).rgb*255.;
  vec4 row=texelFetch(profile,ivec2(p.x,0),0);
  vec4 tide=texelFetch(profile,ivec2(p.x,1),0);
  if (y>row.z-148.) {
    float gust=sin(time*1.4-x*.032)+.53*sin(time*2.7-x*.053);
    float wind=sea(x*.41-time*5.,y*.61);
    float shift=round((gust+wind)*.85/scale);
    vec4 blade=texelFetch(marram,ivec2(clamp(i-shift,0.,size.x-1.),p.y),0);
    if (blade.a>.5) return blade.rgb*255.;
  }
  float edge=tide.x-y;
  if(edge< -20.) return sand;
  float ax=time*2.9, ay=time*5.2;
  float d=y-row.x, beach=row.y-y;
  float cut=sea(x-ax,y-ay);
  float f=tide.z;
  float foamGrain=sea(x*2.6-ax*1.6,y*3.-ay*1.6);
  float runup=edge+cut*8.+foamGrain*2.2;
  if (runup<0.) return sand-12.*ramp(-4.,0.,runup);
  float off=ramp(-45.,-220.,d);
  float deep=ramp(-95.,-392.,d);
  float depth=ramp(12.,163.,beach);
  float flow=sea(x*.42-ax*.71,y*.52-ay*.58);
  float bend=flow*(13.+13.*off)+cut*(5.+4.*off) + 9.*off*sin(x*.037+time*.77+d*.017);
  float v=(y-tide.y+bend+off*(.5-(i-mapping.y)/mapping.z)*65.)/109.;
  float dist=(v-floor(v+.5))*109.;
  float face=ramp(-4.,4.,dist)*ramp(28.,5.,dist);
  float lip=ramp(-27.,0.,dist)*ramp(10.,-2.,dist);
  float chop=sea(x*.8-ax*.64, y*2.6-ay*2.75 + flow*3.);
  float swell=sea(x*.28+ax*.42, y*.61-ay*.91);
  float ripple=sea(x*1.8+ay*.41,y*5.8-ay*1.8+chop*4.);
  float caustic=chop*.74 + ripple*.54 + .41*cut + .39*flow;
  float cap=sat(.48*flow+.4*chop+.36);
  float waveLight=(lip*16.-face*27.)*(cap+.16);
  float gleam=ramp(.39,.67,caustic)*(.3+cap)*14.
    +ramp(.77,.98,caustic)*ramp(.07,.54,ripple)*58.;
  float fleck=(fract(52.982*fract(.06711*i+.005837*pixel.y))-.5)*6.;
  float l = fleck + (gleam+waveLight+flow*9.+cut*5.+chop*7.+swell*16.+ripple*5.)*(.25+.75*depth);
  vec3 color=mix(vec3(121,102,90),vec3(89,105,103),depth)-deep*vec3(18,20,7)+l;
  if(beach<49.) color=mix(color,sand,.28*ramp(49.,-10.,beach));
  float boil = cut*.47+foamGrain*.58+ripple*.23+.22*flow;
  float width = max(0.,1.-abs(dist+4.)*.053);
  float breakZone=ramp(-228.,-123.,d)*ramp(-28.,-67.,d);
  float fizz=boil+.11*swell+width*(.45+.62*breakZone) + breakZone*.42;
  float white=ramp(.96,1.08,fizz) * ramp(-12.,-31.,d);
  float edgeLace = 1.-runup*.18 + .42*boil + .23*flow;
  float edgeWhite = ramp(.23,.49,edgeLace) * (1.-ramp(.40,.92,f+cut*.3)+ramp(.86,1.,f));
  white=max(white,sat(edgeWhite));
  float light = foamGrain*13. + ripple*9. + fleck - 16.*sat(-dist*.13)*breakZone;
  return mix(color,clamp(vec3(249,245,219)+light,0.,255.),white);
}
void main(){
  vec2 pixel=vec2(gl_FragCoord.x,size.y-gl_FragCoord.y)-.5;
  frag=vec4(draw(pixel)/255.,1.);
}
`;
  const program=gl.createProgram();
  for (const [type,src] of [[gl.VERTEX_SHADER,vs],[gl.FRAGMENT_SHADER,fs]]) {
    const sh=gl.createShader(type);
    gl.shaderSource(sh,src);
    gl.compileShader(sh);
    if(!gl.getShaderParameter(sh,gl.COMPILE_STATUS)) throw Error(gl.getShaderInfoLog(sh));
    gl.attachShader(program,sh);
    gl.deleteShader(sh);
  }
  gl.linkProgram(program);
  if(!gl.getProgramParameter(program,gl.LINK_STATUS)) throw Error(gl.getProgramInfoLog(program));
  gl.useProgram(program);
  const uniform=name=>gl.getUniformLocation(program,name);
  const time=uniform('time');
  const textures=['field','ground','marram','profile'].map((name,i)=>{
    gl.activeTexture(gl.TEXTURE0+i);
    gl.uniform1i(uniform(name),i);
    const texture=gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D,texture);
    const filter=i===0?gl.LINEAR:gl.NEAREST;
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,filter);
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,filter);
    return texture;
  });
  function upload(i,type,w,h,format,dataType,data) {
    gl.activeTexture(gl.TEXTURE0+i);
    gl.bindTexture(gl.TEXTURE_2D,textures[i]);
    gl.texImage2D(gl.TEXTURE_2D,0,type,w,h,0,format,dataType,data);
  }
  let profile;
  return {
    resize(s) {
      const {width:w,height:h}=s;
      gl.viewport(0,0,w,h);
      gl.uniform2f(uniform('size'),w,h);
      gl.uniform3f(uniform('mapping'),s.scale,s.padX,s.span);
      const noise=Uint8Array.from(s.tile,n=>Math.min(255,Math.max(0,Math.round(n*85+127.5))));
      upload(0,gl.R8,512,512,gl.RED,gl.UNSIGNED_BYTE,noise);
      upload(1,gl.RGBA8,w,h,gl.RGBA,gl.UNSIGNED_BYTE,new Uint8Array(s.sand.buffer));
      upload(2,gl.RGBA8,w,h,gl.RGBA,gl.UNSIGNED_BYTE,new Uint8Array(s.grass.buffer));
      profile=new Float32Array(w*8);
      for(let i=0;i<w;i++) {
        profile[i*4]=s.line[i]; profile[i*4+1]=s.shore[i]; profile[i*4+2]=s.dunes[i];
      }
      upload(3,gl.RGBA32F,w,2,gl.RGBA,gl.FLOAT,profile);
      if(gl.getError()!==gl.NO_ERROR) throw Error('Texture upload failed');
    },
    draw(s,seconds) {
      s.tide(seconds);
      for(let i=0,k=s.width*4;i<s.width;i++,k+=4) {
        profile[k]=s.front[i]; profile[k+1]=s.crest[i]; profile[k+2]=s.wet[i];
      }
      gl.uniform1f(time,seconds);
      gl.texSubImage2D(gl.TEXTURE_2D,0,0,0,s.width,2,gl.RGBA,gl.FLOAT,profile);
      gl.drawArrays(gl.TRIANGLES,0,3);
    }
  };
}
