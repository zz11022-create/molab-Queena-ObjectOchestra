(() => {
  const reduced = matchMedia('(prefers-reduced-motion: reduce)');
  const fragment = `precision mediump float;
  uniform vec2 resolution; uniform float time;
  float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
  float noise(vec2 p){vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f); return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);}
  float fbm(vec2 p){return noise(p)*.57+noise(p*2.03)*.28+noise(p*4.01)*.15;}
  void main(){vec2 uv=gl_FragCoord.xy/resolution;vec2 p=uv*vec2(3.1,2.1);float t=time*.035;
  vec2 q=vec2(fbm(p+vec2(t,-t*.7)),fbm(p+vec2(4.3-t*.5,t*.6)));
  float f=fbm(p+2.3*q+vec2(t*.35,-t*.2));
  vec3 blue=vec3(.49,.65,.85),pink=vec3(.91,.67,.78),mint=vec3(.68,.85,.80),cream=vec3(.98,.92,.72);
  vec3 col=mix(blue,pink,smoothstep(.27,.73,f));col=mix(col,mint,smoothstep(.48,.75,q.x)*.85);col=mix(col,cream,smoothstep(.51,.66,f)*(1.-smoothstep(.66,.79,f))*.85);
  col=mix(col,vec3(.97,.97,1.),.19);col+=(hash(gl_FragCoord.xy)-.5)*.105;gl_FragColor=vec4(col,1.);}`;
  document.querySelectorAll('.fluid-surface').forEach(surface => {
    const canvas=document.createElement('canvas');canvas.className='fluid-canvas';canvas.setAttribute('aria-hidden','true');
    const gl=canvas.getContext('webgl',{alpha:false,antialias:false,powerPreference:'low-power'});if(!gl)return;
    const shader=(type,source)=>{const s=gl.createShader(type);gl.shaderSource(s,source);gl.compileShader(s);if(!gl.getShaderParameter(s,gl.COMPILE_STATUS)){gl.deleteShader(s);return null;}return s;};
    const vs=shader(gl.VERTEX_SHADER,'attribute vec2 position;void main(){gl_Position=vec4(position,0.,1.);}'),fs=shader(gl.FRAGMENT_SHADER,fragment);if(!vs||!fs)return;
    const program=gl.createProgram();gl.attachShader(program,vs);gl.attachShader(program,fs);gl.linkProgram(program);if(!gl.getProgramParameter(program,gl.LINK_STATUS))return;
    surface.prepend(canvas);gl.useProgram(program);const buffer=gl.createBuffer();gl.bindBuffer(gl.ARRAY_BUFFER,buffer);gl.bufferData(gl.ARRAY_BUFFER,new Float32Array([-1,-1,1,-1,-1,1,-1,1,1,-1,1,1]),gl.STATIC_DRAW);const position=gl.getAttribLocation(program,'position');gl.enableVertexAttribArray(position);gl.vertexAttribPointer(position,2,gl.FLOAT,false,0,0);
    const res=gl.getUniformLocation(program,'resolution'),time=gl.getUniformLocation(program,'time');let elapsed=0,last=0,visible=false,paused=reduced.matches,frame=0;
    const button=document.createElement('button');button.className='motion-toggle';button.type='button';
    const label=()=>{button.textContent=paused?'Resume motion':'Pause motion';button.setAttribute('aria-label',button.textContent+' in this section');};label();(surface.querySelector('.flow-footer')||surface).append(button);
    function draw(){const ratio=Math.min(devicePixelRatio||1,1.25);const w=Math.round(surface.clientWidth*ratio),h=Math.round(surface.clientHeight*ratio);if(canvas.width!==w||canvas.height!==h){canvas.width=w;canvas.height=h;}gl.viewport(0,0,w,h);gl.uniform2f(res,w,h);gl.uniform1f(time,elapsed);gl.drawArrays(gl.TRIANGLES,0,6);}
    function tick(now){frame=0;if(!visible||paused||document.hidden){last=0;return;}if(last)elapsed+=Math.min((now-last)/1000,.1);last=now;draw();frame=requestAnimationFrame(tick);}
    function sync(){if(frame)cancelAnimationFrame(frame);frame=0;last=0;if(visible&&!paused&&!document.hidden)frame=requestAnimationFrame(tick);}
    button.addEventListener('click',()=>{paused=!paused;label();sync();});reduced.addEventListener('change',()=>{paused=reduced.matches;label();sync();});document.addEventListener('visibilitychange',sync);
    new IntersectionObserver(entries=>{visible=entries[0].isIntersecting;sync();},{rootMargin:'100px'}).observe(surface);new ResizeObserver(draw).observe(surface);draw();
    canvas.addEventListener('webglcontextlost',e=>{e.preventDefault();paused=true;sync();canvas.remove();button.remove();});
  });
})();
