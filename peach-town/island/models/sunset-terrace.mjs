import * as T from "three";
import {RoundedBoxGeometry} from "three/addons/geometries/RoundedBoxGeometry.js";
const pi=Math.PI, tau=2*pi, v=(...a)=>new T.Vector3(...a);
function group(parent,x=0,y=0,z=0,ry=0){
  const g=new T.Group(); parent.add(g); g.position.set(x,y,z);g.rotation.y=ry;return g
}
const round=new T.SphereGeometry(1,12,8),
  bead=new T.SphereGeometry(1,7,5), square=new T.BoxGeometry(), rod=new T.CylinderGeometry(1,1,1,10);
const paint = new T.MeshStandardMaterial({vertexColors:true,roughness:.58});
function mesh(p,geo,c,x,y,z,m=paint){
  const o=new T.Mesh(geo,m);
  o.position.set(x,y,z);o.userData.rgb=new T.Color(c);
  p.add(o);return o
}
function ball(p,c,x,y,z,w,h=w,d=w,quality=1){
  const a=mesh(p,quality?round:bead,c,x,y,z,paint);
  a.scale.set(w,h,d);return a
}
function box(p,c,x,y,z,w,h,d,r=0){
  const a=mesh(p,r?new RoundedBoxGeometry(w,h,d,1,r):square,c,x,y,z);
  if (!r) a.scale.set(w,h,d);return a
}
function cyl(p,c,x,y,z,r,h,b=r,seg=28){
  return mesh(p,new T.CylinderGeometry(r,b,h,seg),c,x,y,z)
}
function line(p,c,from,to,r){
  const start=v(...from),end=v(...to),mid=start.clone().lerp(end,.5);
  const o=mesh(p,rod,c,mid.x,mid.y,mid.z);
  o.scale.set(r,start.distanceTo(end),r);
  o.quaternion.setFromUnitVectors(v(0,1,0),end.sub(start).normalize());return o
}
function tube(p,c,pts,r,segments=10){
  const curve=new T.CatmullRomCurve3(pts.map(a=>v(...a)));
  return mesh(p,new T.TubeGeometry(curve,segments,r,6,false),c,0,0,0)
}

// Bake the local transforms into one indexed mesh per material.
function batch(parent){
  const groups=new Map(),a=v();
  parent.updateWorldMatrix(true,true);
  const inv=parent.matrixWorld.clone().invert();
  parent.traverse(o=>{
    if(!o.isMesh)return;
    const mat=o.material;
    if(!groups.has(mat))groups.set(mat,{pos:[],normal:[],index:[],colors:[]});
    const {pos,normal,index,colors}=groups.get(mat);
    const g=o.geometry,attrs=g.attributes,bias=pos.length/3;
    const m=new T.Matrix4().multiplyMatrices(inv,o.matrixWorld);
    const n=new T.Matrix3().getNormalMatrix(m),col=o.userData.rgb;
    for(let j=0;j<attrs.position.count;j++){
      a.fromBufferAttribute(attrs.position,j).applyMatrix4(m);pos.push(a.x,a.y,a.z);
      a.fromBufferAttribute(attrs.normal,j).applyNormalMatrix(n);normal.push(a.x,a.y,a.z);
      const y=attrs.position.getY(j),f=g===round||g===bead?.79+.24*y:1;
      colors.push(col.r*f,col.g*f,col.b*(.3+.7*f));
      if(o.userData.alpha!==undefined)colors.push(j===0?o.userData.alpha:0);
      if(!g.index)index.push(bias+j)
    }
    if(g.index)for(const j of g.index.array)index.push(bias+j)
  });
  parent.clear();
  for(const [mat,{pos,normal,index,colors}] of groups){
    const g=new T.BufferGeometry();
    g.setAttribute("position",new T.Float32BufferAttribute(pos,3));
    g.setAttribute("normal",new T.Float32BufferAttribute(normal,3));
    g.setAttribute("color",new T.Float32BufferAttribute(colors,colors.length/(pos.length/3)));
    g.setIndex(index);
    const obj=new T.Mesh(g,mat);
    obj.receiveShadow=obj.castShadow=!mat.transparent&&mat!==lit;
    if(mat===glass)obj.renderOrder=2;
    parent.add(obj)
  }
}

// Metres, Y up. Beach court on +Z, sea on -Z. Survey point (131,611).
export const sunsetSite=Object.freeze({x:-128.45307890491384,z:137.7177259214476,
  yaw:2.59,rx:9.65,rz:6.55,deck:3.36,left:-6.42,right:-3.58,landing:6.14,count:20,tread:.30});
const toe=sunsetSite.landing+sunsetSite.count*sunsetSite.tread;
const sofas=[[-4.86,1.79,.38],[-1.78,-1.64,.21],[5.17,-1.15,2.53]];
const tables=[[-.96,.10],[6.84,-.36]];
const pots=[[-7.62,.14],[-4.87,-3.76],[3.08,-2.48],[6.22,-3.55]];
const lamps=[[-3.98,-.87],[7.25,-1.82]];
const posts=[[-7.52,1.85],[-.14,-1.98],[-.21,2.01]];
const {rx,rz,deck:H,left:L,right:R,landing:B,tread,count}=sunsetSite;
const ivory=0xffe9d5,peach=0xff9055,orange=0xff6219,violet=0x863da9,
  bronze=0x9c5536,brass=0xf2b574,night=0x49364a;
const range=(n,fn)=>Array.from({length:n},(_,i)=>fn(i));
const panel=(p,c,a,b,y,h,d)=>{
  const [x,z]=a,[u,w]=b;
  const o=box(p,c,(x+u)*.5,y,(z+w)*.5,Math.hypot(u-x,w-z)+.003,h,d);
  o.rotation.y=Math.atan2(z-w,u-x);return o
};
function slab(p,points,y,h,color){
  const shape=new T.Shape(points.map(([x,z])=>new T.Vector2(x,-z)));
  const geometry=new T.ExtrudeGeometry(shape,{depth:h,bevelEnabled:false});
  geometry.rotateX(-pi/2);mesh(p,geometry,color,0,y,0)
}
function ribbon(p,points,width,color,y){
  const edges=[[],[]];
  points.forEach(([x,z],i)=>{
    const [u,w]=points[Math.max(i-1,0)],[a,b]=points[Math.min(i+1,points.length-1)];
    const t=Math.atan2(b-w,a-u);
    for(const k of [0,1]){
      const r=(k-.5)*width;
      edges[k].push([x+r*Math.sin(t),z-r*Math.cos(t)])
    }
  });
  slab(p,edges[0].concat(edges[1].reverse()),y,.009,color)
}
function contour(n){
  const a=Math.acos(R/rx),b=Math.acos(L/rx)-tau;
  return [[R,B],...range(n+1,i=>{
    const t=a+(b-a)*i/n;
    return [rx*Math.cos(t),rz*Math.sin(t)]
  }),[L,B]]
}
function shell(p,glass,lit,metal){
  const rim=contour(80),n=40;
  slab(p,rim,H-.39,.39,ivory);
  const pane=(i,k=1)=>[(rx-1)*Math.cos(i*tau/n)*k,(rz-.95)*Math.sin(i*tau/n)*k];
  slab(p,range(n,i=>pane(i,1.04)),-.07,.26,0xeab18a);
  slab(p,range(n,i=>pane(i,1.013)),H-.54,.18,bronze);
  for(let i=0;i<n;i++){
    const a=pane(i),b=pane(i+1);
    const entrance=i===13;
    const wall=panel(p,0xffba72,a,b,1.51,2.68,.025);
    wall.material=glass;
    box(p,night,a[0],1.51,a[1],.083,2.72,.083);
    if(entrance){
      box(p,bronze,(a[0]+b[0])*.5,1.51,(a[1]+b[1])*.5,.055,2.68,.055)
    }
    panel(p,0xffbe57,a,b,H-.62,.057,.09).material=lit;
    if(i%3!==1)continue;
    const [x,z]=pane(i,.77);
    cyl(p,bronze,x,.54,z,.097,.73,.18,10);
    cyl(p,0xffd589,x,.902,z,.61,.09,.61,24);
    cyl(p,brass,x,1.105,z,.039,.39,.09,10);
    cyl(p,0xffd378,x,1.32,z,.162,.23,.24,20).material=lit;
    const phi=i*tau/n;
    for(const sign of [-1,1]){
      const chair=group(p,x+sign*.95*Math.sin(phi),.17,z-sign*.95*Math.cos(phi),-phi+sign*pi*.5);
      cyl(chair,bronze,0,.21,0,.075,.42,.23,10);
      box(chair,peach,0,.46,0,.75,.2,.71,.095);
      box(chair,orange,0,.72,-.29,.76,.62,.16,.08)
    }
  }
  cyl(p,0x784336,0,1.53,0,2.98,2.84,2.98,36).scale.z=.67;
  for(let i=0;i<rim.length-1;i++){
    const a=rim[i],b=rim[i+1];
    if(Math.hypot(a[0]-b[0],a[1]-b[1])<.004)continue;
    panel(p,0xffcb7a,a,b,H+.057,.07,.082).material=lit;
    panel(p,0xb2edff,a,b,H+.51,.93,.014).material=glass;
    line(p,0xfce7dd,[a[0],H+1,a[1]],[b[0],H+1,b[1]],.036).material=metal;
    if(i%3===1)cyl(p,0xe1bdac,a[0],H+.53,a[1],.034,1,.034,8).material=metal
  }
}
function stairs(p,metal,lit){
  const rise=H/count;
  for(let i=0;i<count;i++){
    const y=H-i*rise,z=B+(i+.5)*tread;
    box(p,0x5edfc9,-5,y/2,z,R-L,y,tread);
    {
      box(p,0x9befcf,-5,y-.016,z,R-L,.032,tread);
      if(i%4===0)box(p,0xffda92,-5,y-.066,z+tread/2,1.83,.018,.014).material=lit
    }
  }
  for(const x of [L,R]){
    const riser=box(p,ivory,x,1.82,(B+toe)/2,.23,.49,Math.hypot(H,toe-B)+.15);
    riser.rotation.x=Math.atan2(H,toe-B);
    const rail=0xfadac8;
    for(let i=0;i<=count;i+=4)cyl(p,rail,x,H-i*rise+.63,B+i*tread,.045,.81,.045,10).material=metal;
    line(p,rail,[x,H+1,B],[x,1,toe],.055).material=metal;
  }
}
function loveseat(p,[x,z,t]){
  const sofa=group(p,x,H,z,t);
  box(sofa,0xba7856,0,.114,0,2.58,.22,1.19,.105);
  box(sofa,ivory,0,.32,0,2.96,.43,1.49,.205);
  box(sofa,ivory,0,.78,-.522,2.92,1.22,.57,.282).rotation.x=-.122;
  for(const s of [-1,1]){
    box(sofa,0xff9568,.585*s,.531,.195,1.16,.346,1.15,.17);
    const arm=box(sofa,ivory,s*1.318,.709,-.041,.413,.839,1.476,.206);
    arm.rotation.x=.355;
    {
      const pad=box(sofa,s===-1?violet:0x9b54c3,.541*s,1.013,-.131,.881,.819,.323,.159);
      pad.rotation.set(-.31,s*.08,s*-.125)
    }
  }
}
function furniture(p,lit,metal,glass){
  for(const [x,z] of tables){
    cyl(p,bronze,x,H+.065,z,.41,.13);
    cyl(p,0xf4cbb9,x,H+.401,z,.583,.612).material=metal;
    cyl(p,0xffdcc4,x,H+.722,z,.598,.043).material=metal;
    for(const s of [-1,1]){
      const g=group(p,x+s*.211,H+.75,z+s*.067);
      cyl(g,0xb54e13,0,.165,0,.125,.316,.098,16);
      cyl(g,0xffac34,0,.32,0,.125,.045,.121,16);
      cyl(g,0xffeee1,0,.192,0,.139,.382,.112,16).material=glass;
      cyl(g,ivory,0,.384,0,.147,.017,.147,16);
      line(g,peach,[0,.37,0],[s*.047,.59,0],.015)
    }
  }
  for(const [x,z] of lamps){
    cyl(p,0xffc8a5,x,H+.404,z,.378,.808).material=metal;
    cyl(p,bronze,x,H+.84,z,.224,.08);
    ball(p,0xffe19c,x,H+1.209,z,.349).material=lit
  }
  for(const [x,z] of pots){
    box(p,ivory,x,H+.358,z,1.216,.716,1.202,.067);
    cyl(p,0x735533,x,H+.717,z,.559,.021);
    for(let i=0;i<21;i++){
      const a=2.4*i,r=.57*(i/21),h=1.18-.61*r+.31*Math.cos(5*i);
      const leaf=group(p,x+r*.52*Math.sin(a),H+.69,z+r*.52*Math.cos(a),a);
      const o=ball(leaf,[0x539951,0x8db733,0x1b8068,0xc4cb3d][i%4],0,h*.42,.29,.106,h*.58,.056,0);
      o.rotation.x=.26+r;
      if(i<5){
        line(leaf,0xc0a743,[0,0,0],[0,h+.25,.33],.017);
        ball(leaf,0xffdb98,0,h+.22,.33,.078,.34,.075,0).rotation.x=.18
      }
    }
  }
}
// A tensioned three-point shade: its curved hems meet a high mast above
// the mural and two lower anchors. Both sides share a single surface.
function awning(p,lit,metal,sail){
  const a=v(-7.97,H+5.98,-.81),b=v(-6.44,H+3.22,2.34),d=v(-.5,H+3.32,-2.06);
  const n=20,xyz=[],idx=[];
  function point(i,j){
    const q=i/n,r=j/n,h=1-q-r;
    const pt=a.clone().multiplyScalar(h).addScaledVector(b,q).addScaledVector(d,r);
    pt.y-=3.08*h*(1-h)+1.02*q*r;
    pt.x+=1.67*h*q;pt.z+=1.75*h*r-1.32*q*r;
    return pt.toArray()
  }
  for(let i=0;i<=n;i++)for(let j=0;j<=n-i;j++){
    const k=xyz.length/3,l=k+n+1-i;
    xyz.push(...point(i,j));
    if(i+j<n)idx.push(k,l,k+1);
    if(i+j<n-1)idx.push(k+1,l,l+1)
  }
  const geo=new T.BufferGeometry();
  geo.setAttribute("position",new T.Float32BufferAttribute(xyz,3));
  geo.setIndex(idx);geo.computeVertexNormals();mesh(p,geo,orange,0,0,0,sail);
  line(p,brass,[-8.33,H,-1.15],a.toArray(),.089).material=metal;
  ball(p,ivory,a.x,a.y,a.z,.129).material=metal;

  const top=group(p,-3.76,H+3.37,.01,-.08);
  function cap(w,d,r,y,height,c,m){
    const arc=range(4,i=>range(10,j=>{
      const a=(i+j/(9))*pi*.5;
      return [(i===0||i===3?w:-w)+r*Math.cos(a),(i<2?d:-d)+r*Math.sin(a)]
    })).flat();
    slab(top,arc,y,height,c);
    if(m)top.children.at(-1).material=m
  }
  cap(2.76,1.04,1.54,-.26,.495,orange);
  for(const f of [i=>point(0,i),i=>point(i,0),i=>point(i,n-i)])
    tube(p,0xffab43,range(n+1,f),.038,n);
  cap(2.76,1.04,1.421,-.308,.05,0xffd888,lit);
  cap(2.76,1.04,1.343,-.323,.03,0xff7030);
}
function mural(p,metal){
  const wall=group(p,-6.55,H,-1.55,-.644);
  box(wall,ivory,0,1.54,0,3.99,3.08,.21,.057);
  for(let i=0;i<13;i++)box(wall,0xffc998,.72+.102*i,1.54,.145,.058,3.08,.076).material=metal;
  ball(wall,0xff7535,-.664,1.416,.125,1.026,1.098,.053);
  ball(wall,0x368b72,-1.086,2.544,.16,.643,.146,.058).rotation.z=-.33;
  tube(wall,night,[[-1.76,1.54,.2],[-1.39,2.181,.2],[-.749,2.395,.2],[-.449,2.336,.2],[-.26,2.553,.2],[.21,2.676,.2]],.055,21);
  box(wall,violet,.128,.978,.225,3.472,.386,.04).rotation.z=.503
}
const metal=new T.MeshStandardMaterial({vertexColors:true,roughness:.24,metalness:.34});
const glass=new T.MeshStandardMaterial({vertexColors:true,roughness:.12,transparent:true,opacity:.166,
  depthWrite:false,side:T.DoubleSide});
const sail=new T.MeshStandardMaterial({vertexColors:true,roughness:.72,side:T.DoubleSide,emissive:0xae380b});
const lit=new T.MeshBasicMaterial({vertexColors:true});
// Returns a static local-space group. Pass true to apply the bay transform.
export function createSunsetTerrace(atSite=false){
  const model=new T.Group(),p=group(model),shade=group(model);
  model.name="SunsetTerrace";p.name="Pavilion";shade.name="Canopy";
  // Single merged translucent mesh for warm pools and contact shadows.
  {
    const ao=new T.MeshBasicMaterial({vertexColors:true,transparent:true,depthWrite:false});
    function pool(x,z,w,d,alpha,color,y=H+.016){
      const geo=new T.CircleGeometry(1,26);
      geo.rotateX(-pi/2);geo.scale(w,1,d);
      const disc=mesh(p,geo,color,x,y,z,ao);
      disc.userData.alpha=alpha;
      return disc
    }
    for(const [x,z,t] of sofas)pool(x,z,2.47,1.29,.67,0x481528).rotation.y=t;
    for(const [x,z] of [...pots,...tables,...lamps])pool(x,z,1.3,1.09,.59,0x442029);
    for(const [x,z] of lamps)pool(x,z,2.2,2.2,.78,0xffb43d,H+.019);
    pool(0,0,11.7,8.3,.74,0x371420,.047)
  }
  for(const [x,z] of posts)cyl(p,0xffdfbb,x,H+1.615,z,.077,3.23,.077,12).material=metal;
  shell(p,glass,lit,metal);stairs(p,metal,lit);
  for(const sofa of sofas)loveseat(p,sofa);
  {
    furniture(p,lit,metal,glass);mural(p,metal);
    const curve=new T.CatmullRomCurve3([[-5,6.14],[-4.78,4.32],[-2.3,3.47],[.74,2.21],[1.71,-.7],[1,-3],[-1.33,-4.73],[-3.3,-5.97]].map(([x,z])=>v(x,0,z)));
    ribbon(p,curve.getSpacedPoints(49).map(q=>[q.x,q.z]),.426,0xff8043,H+.004)
  }
  awning(shade,lit,metal,sail);
  batch(p);batch(shade);
  if(atSite){
    model.position.set(sunsetSite.x,0,sunsetSite.z);
    model.rotation.y=sunsetSite.yaw
  }
  return model
}
