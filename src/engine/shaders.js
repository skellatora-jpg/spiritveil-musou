// GLSL for the Spiritveil cel-shaded renderer.
// Instanced attribute layout (per instance, 24 floats): mat4 model (16) | rgba color (4) | extra (4): emissive, flash, outlineScale, alphaCut

export const LIT_VS = `#version 300 es
layout(location=0) in vec3 aPos;
layout(location=1) in vec3 aNrm;
layout(location=2) in vec3 aCol;
layout(location=3) in vec4 iM0; layout(location=4) in vec4 iM1; layout(location=5) in vec4 iM2; layout(location=6) in vec4 iM3;
layout(location=7) in vec4 iColor;
layout(location=8) in vec4 iExtra;
uniform mat4 uVP;
uniform vec3 uEye;
uniform float uOutline;   // 0 = lit pass, >0 = outline width
out vec3 vN; out vec3 vCol; out vec3 vW; out vec4 vExtra; out float vFog;
uniform vec2 uFog; // start, end
void main(){
  mat4 M = mat4(iM0,iM1,iM2,iM3);
  vec3 n = normalize(mat3(M) * aNrm);
  vec4 w = M * vec4(aPos,1.0);
  if(uOutline > 0.0){
    float d = length(uEye - w.xyz);
    w.xyz += n * uOutline * iExtra.z * (0.6 + d*0.012);
  }
  vN = n; vCol = aCol * iColor.rgb; vW = w.xyz; vExtra = iExtra;
  vFog = clamp((length(uEye - w.xyz) - uFog.x)/(uFog.y-uFog.x), 0.0, 1.0);
  gl_Position = uVP * w;
}`;

export const LIT_FS = `#version 300 es
precision highp float;
in vec3 vN; in vec3 vCol; in vec3 vW; in vec4 vExtra; in float vFog;
uniform vec3 uSun; uniform vec3 uSunCol; uniform vec3 uSky; uniform vec3 uGround; uniform vec3 uFogCol; uniform vec3 uEye;
uniform float uOutline; uniform vec3 uOutlineCol; uniform float uTime; uniform float uStill;
out vec4 o;
void main(){
  if(uOutline > 0.0){ o = vec4(mix(uOutlineCol, uFogCol, vFog*0.85),1.0); return; }
  vec3 n = normalize(vN);
  float ndl = dot(n, normalize(uSun));
  float band = ndl > 0.55 ? 1.0 : ndl > 0.05 ? 0.72 : 0.42;   // 3-step anime ramp
  vec3 hemi = mix(uGround, uSky, n.y*0.5+0.5);
  vec3 c = vCol * (hemi*0.78 + uSunCol*band*0.72) * 1.08;
  vec3 v = normalize(uEye - vW);
  float rim = pow(1.0 - max(dot(n,v),0.0), 3.0);
  c += rim * 0.35 * uSky * step(0.3, rim);
  c += vCol * vExtra.x;                                        // emissive
  c = mix(c, vec3(1.0,0.96,0.9), clamp(vExtra.y,0.0,1.0));     // hit flash
  float g = dot(c, vec3(0.299,0.587,0.114));
  c = mix(c, vec3(g)*vec3(0.95,0.97,1.05), uStill);            // Great Stillness colour drain
  c = mix(c, uFogCol, vFog);
  o = vec4(c, 1.0);
}`;

export const SKY_VS = `#version 300 es
const vec2 P[3] = vec2[3](vec2(-1,-1), vec2(3,-1), vec2(-1,3));
out vec2 vUv;
void main(){ vUv = P[gl_VertexID]; gl_Position = vec4(P[gl_VertexID],0.9999,1.0); }`;

export const SKY_FS = `#version 300 es
precision highp float;
in vec2 vUv; uniform mat4 uInvVP; uniform vec3 uZenith; uniform vec3 uHorizon; uniform vec3 uSun; uniform float uTime; uniform vec3 uVeil; uniform float uStill;
out vec4 o;
float h(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float n2(vec2 p){ vec2 i=floor(p), f=fract(p); f=f*f*(3.-2.*f); return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y); }
void main(){
  vec4 p = uInvVP * vec4(vUv, 1.0, 1.0); vec3 d = normalize(p.xyz/p.w);
  float t = clamp(d.y*1.6+0.1, 0.0, 1.0);
  vec3 c = mix(uHorizon, uZenith, t);
  float s = max(dot(d, normalize(uSun)), 0.0);
  c += pow(s, 220.0)*1.5 + pow(s, 8.0)*0.18*uHorizon;
  vec2 cp = d.xz/(d.y+0.25)*1.4 + vec2(uTime*0.01, 0.0);
  float cl = n2(cp*1.3)*0.6 + n2(cp*3.1)*0.3 + n2(cp*7.0)*0.1;
  cl = smoothstep(0.5, 0.85, cl) * smoothstep(0.0, 0.25, d.y);
  c = mix(c, mix(uHorizon*1.15, vec3(1.0), 0.35), cl*0.55);
  // Spiritveil aurora ribbons
  float a = sin(d.x*6.0 + uTime*0.15 + n2(d.xz*4.0+uTime*0.05)*4.0)*0.5+0.5;
  c += uVeil * pow(a, 6.0) * smoothstep(0.15, 0.6, d.y) * 0.6;
  float g = dot(c, vec3(0.299,0.587,0.114)); c = mix(c, vec3(g), uStill);
  o = vec4(c,1.0);
}`;

// Billboard / ground-decal particles. Per instance: pos(3) size(1) | rgba(4) | rot, kind, flat, stretch
export const FX_VS = `#version 300 es
layout(location=0) in vec2 aQ;
layout(location=1) in vec4 iPos; layout(location=2) in vec4 iCol; layout(location=3) in vec4 iP;
uniform mat4 uVP; uniform vec3 uRight; uniform vec3 uUp;
out vec2 vUv; out vec4 vCol; out float vKind;
void main(){
  float c = cos(iP.x), s = sin(iP.x);
  vec2 q = vec2(aQ.x*c - aQ.y*s, aQ.x*s + aQ.y*c);
  q.y *= max(iP.w, 1.0);
  vec3 w;
  if(iP.z > 0.5) w = iPos.xyz + vec3(q.x, 0.0, q.y) * iPos.w;
  else w = iPos.xyz + (uRight*q.x + uUp*q.y) * iPos.w;
  vUv = aQ; vCol = iCol; vKind = iP.y;
  gl_Position = uVP * vec4(w,1.0);
}`;

export const FX_FS = `#version 300 es
precision highp float;
in vec2 vUv; in vec4 vCol; in float vKind; out vec4 o;
void main(){
  float r = length(vUv);
  float a;
  if(vKind < 0.5){ a = smoothstep(1.0, 0.0, r); a*=a; }                                  // soft glow
  else if(vKind < 1.5){ vec2 p=vUv; a = smoothstep(1.0,0.75, length(vec2(p.x*1.8, p.y))) * smoothstep(-1.0,-0.2,p.y); } // petal
  else if(vKind < 2.5){ a = smoothstep(0.12,0.0,abs(r-0.85)) ; }                            // ring
  else if(vKind < 3.5){ a = smoothstep(1.0,0.0,r)*0.55; }                                   // blob shadow (darken)
  else if(vKind < 4.5){ a = smoothstep(1.0,0.2,abs(vUv.x)*2.5) * smoothstep(1.0,0.0,abs(vUv.y)); } // streak / slash
  else if(vKind < 5.5){ float ring = smoothstep(0.08,0.0,abs(r-0.92)); a = max(ring, step(r,1.0)*0.18); } // telegraph disc
  else { vec2 p = abs(vUv); a = step(p.x+p.y, 1.0) * (1.0 - (p.x+p.y)) * 2.0; }                // diamond shard
  if(a < 0.01) discard;
  o = vec4(vCol.rgb, vCol.a * a);
}`;
