import * as T from 'three';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';
import { mergeGeometries, mergeVertices } from 'three/addons/utils/BufferGeometryUtils.js';
const {sin,cos,PI,abs,sqrt,pow}=Math, V=(...a)=>new T.Vector3(...a);
const mat=(name,color,metalness=0,roughness=.42)=>Object.assign(new T.MeshStandardMaterial({color,metalness,roughness}),{name});
// Soft broad cool reflection, warm rim and very fine pearl powder.
function pearl(){
 const m=new T.MeshPhysicalMaterial({name:'Pearl vinyl',color:0xf8e7e0,roughness:.423,metalness:.075,clearcoat:.23,clearcoatRoughness:.31,iridescence:.18,iridescenceIOR:1.37,iridescenceThicknessRange:[320,390]});
 return m
}
function finishPearl(m){
 m.onBeforeCompile=shader=>{
 shader.vertexShader='varying vec3 pearlP;\n'+shader.vertexShader.replace('#include <begin_vertex>','#include <begin_vertex>\npearlP=position;');
 shader.fragmentShader='varying vec3 pearlP;\n'+shader.fragmentShader.replace('#include <opaque_fragment>',`
    vec3 Pn = normalize(normal);
    vec3 Pv = normalize(vViewPosition);
    float ndv = clamp(dot(Pn,Pv),0.,1.);
    vec3 R = reflect(-Pv,Pn);
    float u = R.x*.8+R.y*.6;
    float v = R.y*.8-R.x*.6;
    float fall = pow(1.-ndv,2.5);
    float softbox = exp(-pow(abs((u-.72)*2.9),2.)-pow(abs((v-.13)*2.1),2.))*smoothstep(-.2,.42,R.z);
    float horizon = exp(-pow(abs((R.y-.44)*4.),2.))*smoothstep(.35,1.,R.x);
    vec3 seed=fract(pearlP*vec3(431.41,547.6,312.3));
    seed+=dot(seed,seed.yzx+17.3);
    float flake=fract((seed.x+seed.y)*seed.z);
    vec3 col = outgoingLight*vec3(.994,.987,1.0);
    col = col/(1.+.31*max(vec3(0),col-.50));
    col = mix(col,col*vec3(.89,.94,1.105),softbox);
    col+=vec3(.072,.128,.255)*softbox+vec3(.32,.19,.095)*horizon;
    col+=fall*vec3(.39,.19,.06)*(.9-.6*Pn.x);
    col+=vec3(.77,.52,.24)*pow(1.-ndv,6.)*max(0.,-.8*Pn.x+.53*Pn.y);
    col+=(flake-.5)*(.027+.052*softbox);
    outgoingLight=col;
    #include <opaque_fragment>`);
 };
}
const cloud=pearl(),eye=mat('Ink',0x120e14,.06,.36),mint=mat('Seafoam',0x86cdb6),deep=mat('Mint edging',0x5ab79e),lace=mat('Vanilla',0xffefcf,0,.62),gum=mat('Tangerine',0xf97810,.13,.21),grip=mat('Citrus',0xffa738),belt=mat('Graphite',0x403947,.1,.6),silver=mat('Brushed silver',0xdce0e8,.79,.30),trim=mat('Polished trim',0xfff5ec,.94,.2),copper=mat('Rose copper',0xff9472,.76,.29),wood=mat('Pencil',0xffc584);
const group=(parent,name,x=0,y=0,z=0)=>{let g=new T.Group();g.name=name;g.position.set(x,y,z);parent?.add(g);return g};
function part(g,geo,m,x=0,y=0,z=0){let a=new T.Mesh(geo,m);a.position.set(x,y,z);g.add(a);return a}
function oval(g,m,x,y,z,w,h,d,n=20){let a=part(g,new T.SphereGeometry(1,n,Math.round(n*.66)),m,x,y,z);a.scale.set(w,h,d);return a}
function box(g,m,x,y,z,w,h,d,r){return part(g,r<.02?new T.BoxGeometry(w,h,d):new RoundedBoxGeometry(w,h,d,2,r),m,x,y,z)}
function line(g,m,points,r,n=12,sides=8,loop=false){return part(g,new T.TubeGeometry(new T.CatmullRomCurve3(points.map(p=>V(...p)),loop),n,r,sides,loop),m)}
// A smooth implicit union, meshed radially with analytic-distance normals.
const lobes=[[-.44,.69,.615,.645,.562],[.47,.325,.526,.501,.50],[-.54,-.59,.597,.602,.558],[.398,-.645,.546,.554,.52],[0,-.15,.819,.894,.626]];
const smin=(a,b,k)=>Math.min(a,b)-Math.max(0,k-abs(a-b))**2/(4*k);
function field(x,y,z){
 let d=5;
 for(let [i,[cx,cy,rx,ry,rz]] of lobes.entries()){
 const f=(sqrt(((x-cx)/rx)**2+((y-cy)/ry)**2+(z/rz)**2)-1)*rz;
 d=smin(d,f,i===4?.18:.087);
 }return d
}
function edge(f,n=1.95){let a=0,b=n;for(let i=0;i<18;i++){let t=(a+b)/2;if(f(t)<0)a=t;else b=t}return (a+b)/2}
function bodygeo(){
 const geo=new T.SphereGeometry(1,110,76),p=geo.attributes.position,no=geo.attributes.normal;
 const colors=[],e=.002;
 for(let i=0;i<p.count;i++){
 let v=V().fromBufferAttribute(p,i),{x,y,z}=v.multiplyScalar(edge(t=>field(v.x*t,v.y*t,v.z*t)));
 p.setXYZ(i,x,y,z);
 const normal=V(field(x+e,y,z)-field(x-e,y,z),field(x,y+e,z)-field(x,y-e,z),field(x,y,z+e)-field(x,y,z-e)).normalize();
 no.setXYZ(i,...normal.toArray());
 const bag=Math.exp(-((x-.44)**2/.127+(y+.71)**2/.086))*Math.max(0,z)*.41;
 const warm=Math.max(0,-normal.y)*.14;
 colors.push(1-bag,1-warm-bag,1-warm*1.35-bag)
 }geo.setAttribute('color',new T.Float32BufferAttribute(colors,3));return geo
}
function ribbon(parent){
 const points=[],faces=[],width=.058,col=12,N=144;
 function curve(t,h=0){
 let x=sin(t),z=cos(t);
 const d=edge(r=>field(r*x,-.29-.56*r*x+h,r*z));
 return V(d*x,-.29-.56*d*x+h,d*z)
 }
 for(let i=0;i<N;i++){
 let t=i*2*PI/N,c=curve(t),tang=curve(t+.001).sub(curve(t-.001)).normalize();
 let up=curve(t,.005).sub(c);up.addScaledVector(tang,-tang.dot(up)).normalize();
 const out=tang.clone().cross(up);
 for(let j=0;j<col;j++){
 let a=2*PI*j/col,off=width*Math.sign(cos(a))*abs(cos(a))**.42;
 let v=c.clone().addScaledVector(up,off).addScaledVector(out,.012+.014*Math.sign(sin(a))*abs(sin(a))**.52);
 points.push(...v.toArray());let s=i*col,f=(i+1)%N*col,k=(j+1)%col;faces.push(s+j,s+k,f+j,f+j,s+k,f+k)
 }}
 const geo=new T.BufferGeometry();geo.setAttribute('position',new T.Float32BufferAttribute(points,3));geo.setIndex(faces);geo.computeVertexNormals();part(parent,geo,belt);
 const buck=group(parent,'Clasp',...curve(-.46).toArray());
 const vx=curve(-.45).sub(curve(-.47)).normalize(),vz=vx.clone().cross(curve(-.46,.01).sub(curve(-.46,-.01))).normalize();
 buck.quaternion.setFromRotationMatrix(new T.Matrix4().makeBasis(vx,vz.clone().cross(vx),vz));
 line(buck,trim,[[-.054,.067,.03],[.054,.067,.03],[.066,.057,.03],[.066,-.057,.03],[.054,-.067,.03],[-.054,-.067,.03],[-.066,-.057,.03],[-.066,.057,.03]],.0105,32,7,true)
}
function handbag(b){
 box(b,silver,0,0,0,.65,.475,.254,.105);
 box(b,trim,0,.027,.09,.617,.403,.105,.052);
 box(b,silver,0,.037,.109,.606,.383,.089,.044);
 for(let s of [-1,1]){
 box(b,silver,s*.313,.003,0,.096,.321,.211,.046);
 box(b,trim,s*.313,.15,0,.1,.025,.204,.011)
 }
 const pencil=group(b,'Pencil',.321,.129,0);pencil.rotation.z=-.20;
 for(const [m,y,h,r1,r2] of [[gum,.101,.236,.026,.026],[wood,.255,.072,.006,.026],[eye,.303,.024,.0001,.007]])part(pencil,new T.CylinderGeometry(r1,r2,h,6),m,0,y,0);
 const pin=group(b,'Pin',0,-.013,.167);
 for(let s of [-1,1]){
 let fruit=oval(pin,copper,.037*s,0,0,.066,.092,.071);fruit.rotation.z=-s*.31;
 let leaf=oval(pin,silver,.037*s,.113,0,.055,.016,.021,10);leaf.rotation.z=s*.57;
 }
 let band=part(pin,new T.TorusGeometry(.133,.009,8,44),trim,0,.002,0);band.rotation.order='ZXY';band.rotation.set(1.40,0,.32);
 for(let j=0;j<23;j++)box(b,trim,-.245+j*.022,-.128,.154,.012,.003,.002,.0008)
}
// Rounded shoe last: each loop is [height, half width, heel, toe, exponent].
// The toe broadens and the collar pinches in towards the foot.
function last(g,m,rows,n=40){
 const vs=[],ix=[],power=(v,p)=>Math.sign(v)*Math.abs(v)**p;
 rows.forEach(([y,w,a,b,p=.75],i)=>{
  for(let k=0;k<n;k++){
    let ang=k*2*PI/n,x=power(sin(ang),p),z=power(cos(ang),p);
    vs.push(w*x*(.969+.06*z),y,(a+b+(b-a)*z)/2);
    let u=i*n+k,v=i*n+(k+1)%n;
    if(i)ix.push(u-n,v-n,u,v-n,v,u);
    if(k>=2){if(!i)ix.push(0,k,k-1);else if(i===rows.length-1)ix.push(i*n,u-1,u)}
  }
 });
 const geo=new T.BufferGeometry();geo.setAttribute('position',new T.Float32BufferAttribute(vs,3));geo.setIndex(ix);geo.computeVertexNormals();part(g,geo,m)
}
function shoe(g){
 oval(g,cloud,0,.753,0,.193,.354,.188);
 last(g,gum,[[.026,.337,-.438,.61],[.031,.361,-.463,.632],[.054,.385,-.48,.65],[.115,.391,-.483,.655],[.16,.388,-.48,.651],[.187,.375,-.468,.638],[.192,.36,-.46,.62]]);
 last(g,lace,[[.169,.37,-.47,.63],[.18,.39,-.483,.65],[.212,.391,-.483,.65],[.23,.381,-.472,.642],[.234,.34,-.446,.60]]);
 last(g,mint,[[.211,.372,-.46,.625],[.245,.382,-.464,.631],[.32,.378,-.46,.617],[.383,.367,-.454,.581],[.425,.355,-.45,.527],[.447,.346,-.449,.459],[.459,.342,-.446,.33],[.52,.339,-.438,.259],[.61,.329,-.433,.164],[.644,.315,-.416,.121],[.67,.28,-.397,.085]]);
 // padded collar, tongue
 last(g,mint,[[.56,.322,-.425,.174],[.595,.374,-.47,.184],[.66,.38,-.478,.188],[.713,.354,-.45,.171],[.736,.32,-.428,.145],[.74,.28,-.392,.1],[.718,.242,-.351,.091],[.679,.22,-.34,.08]]);
 oval(g,deep,0,.689,-.167,.26,.039,.242);
 oval(g,deep,0,.539,.242,.226,.106,.262).rotation.x=.615;
 const piping=mat('Pearl mint',0xb7ead5,0,.5);
 // Wrapped mudguard and inset double-stitched front edge
 for(let s of [-1,1]){
  // Toe-cap piping and stitches conform to the surface of the shoe last.
  const point=(t,h=0)=>{
    let y=.449-.204*t**3-h;
    const path=[[.211,.372,-.46,.625],[.245,.382,-.464,.631],[.32,.378,-.46,.617],[.383,.367,-.454,.581],[.425,.355,-.45,.527],[.447,.346,-.449,.459],[.459,.342,-.446,.33]];
    let i=path.findIndex(r=>r[0]>=y);let a=path[i-1],b=path[i];
    const [_,w,back,front]=a.map((q,j)=>q+(b[j]-q)*(y-a[0])/(b[0]-a[0]));
    let v=cos(t*1.177)**.75;
    return [s*(w+.003)*(sin(t*1.177)**.75)*(.969+.06*v),y,(back+front+(front-back)*v)*.5+.001]
  };
  line(g,deep,Array.from({length:21},(_,i)=>point(i/20)),.0065,35,7);
  for(let i=0;i<13;i++){
   let k=i/13;
   line(g,lace,[point(k,.013),point(k+.038,.013)],.0032,3,5)
  }
  line(g,piping,[[s*.36,.244,.362],[s*.378,.335,.227],[s*.349,.428,.136],[s*.323,.538,-.03],[s*.307,.555,-.227],[s*.24,.528,-.356]],.013,20,7);

  line(g,mint,[[s*.236,.433,.371],[s*.245,.488,.28],[s*.246,.552,.20],[s*.235,.638,.118]],.047,12);
  for(let j=0;j<3;j++)box(g,piping,s*(.356-j*.001),.367,-.09+.057*j,.031,.115,.032,.014).rotation.x=.43;
 }
 for(let i=0;i<3;i++){
 let y=.461+i*.076,z=.355-i*.096,r=.238-.006*i;
 for(let s of [-1,1]){
 const ring=part(g,new T.TorusGeometry(.036,.008,6,14),trim,s*r,y+.015,z+.012);ring.rotation.x=-.84
 }
 line(g,lace,[[-r,y-.014,z-.017],[-r,y+.029,z+.018],[-r*.76,y+.064,z+.045],[0,y+.083,z+.052],[r*.76,y+.064,z+.045],[r,y+.029,z+.018],[r,y-.014,z-.017]],.032,20,10)
 }
 box(g,deep,0,.565,-.451,.137,.29,.057,.025);
 box(g,grip,0,.695,-.48,.092,.039,.025,.01);
 // Separate translucent-looking orange tread blocks with a peach-shaped stamp underfoot.
 for(let i=0;i<8;i++){
  let z=-.357+.124*i,w=[.165,.242,.271,.278,.286,.294,.27,.202][i];
  for(let s of [-1,1]){
   const x=i===3||i===4?.112:.023;
   box(g,grip,(x+w)*s*.5,.018,z,w-x,.033,.082,.015).rotation.y=.17*s
  }
 }
 for(const s of [-1,1]){
 oval(g,grip,s*.033,.022,.078,.052,.018,.072,12).rotation.y=s*.24;
 oval(g,grip,s*.038,.022,-.015,.043,.014,.016,10).rotation.y=-s*.45
 }
 for(let i=-6;i<=6;i++){
 const a=i*.178,z=.086+.566*Math.pow(cos(a),.75),x=.386*Math.sign(a)*Math.abs(sin(a))**.75*(.969+.06*cos(a));
 box(g,gum,x,.09,z,.012,.074,.012,.005)
 }
}

// Merge rigid parts by material.
function batch(g){
 g.updateWorldMatrix(true,true);const inv=g.matrixWorld.clone().invert(),parts=new Map();
 g.traverse(o=>{if(!o.isMesh)return;const geo=o.geometry.index?o.geometry.toNonIndexed():o.geometry.clone();geo.applyMatrix4(new T.Matrix4().multiplyMatrices(inv,o.matrixWorld));geo.deleteAttribute('uv');if(!parts.has(o.material))parts.set(o.material,[]);parts.get(o.material).push(geo)});
 g.clear();for(const [m,geos] of parts){let mesh=part(g,mergeVertices(mergeGeometries(geos),1e-5),m);mesh.name=g.name+'_'+m.name.replace(/ /g,'_')}
}
export function createDudu(){
 const root=group(null,'Dudu'),torso=group(root,'Torso',0,1.987,0);
 torso.rotation.set(.02,0,-.025);
 const skin=cloud.clone();skin.vertexColors=true;part(torso,bodygeo(),skin).name='Bloom';
 for(let s of [-1,1]){
 const x=-.049+s*.136,y=.277,z=edge(t=>field(x,y,t));
 const e=group(torso,'Eye'+(s===-1?'A':'B'),x,y,z);
 let a=part(e,new T.CapsuleGeometry(.053,.148,8,24),eye,0,0,.013);a.scale.z=.71;a.rotation.x=-.194;a.rotation.y=.15*s;
 const arm=group(torso,s===-1?'LeftArm':'RightArm',s*.856,-.107,.135);
 arm.rotation.set(s<0?-.44:-.19,0,s<0?-.52:.88);
 const hand=part(arm,new T.CapsuleGeometry(.209,.336,7,20),cloud,0,-.197,.049);hand.scale.x=1.025;
 const foot=group(root,s===-1?'LeftShoe':'RightShoe',s*.508,.017,0);foot.rotation.y=s*.128;shoe(foot);batch(foot)
 }
 const strap=group(torso,'Strap');ribbon(strap);batch(strap);
 const bag=group(torso,'Bag',.435,-.656,.653);bag.rotation.set(.015,.26,.12);handbag(bag);batch(bag);
 finishPearl(skin);
 finishPearl(cloud);
 root.traverse(o=>{if(o.isMesh)o.castShadow=o.receiveShadow=true});
 return root
}
