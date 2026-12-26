import { readFile,writeFile } from "node:fs/promises";
const chars="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
function from64(s){s=s.replace(/\s/g,"");const a=new Uint8Array(Math.floor(s.length*3/4)-((s.endsWith("=="))?2:(s.endsWith("=")?1:0)));let i=0;for(let q=0;q<s.length;q+=4){const b=(chars.indexOf(s[q])<<18)+(chars.indexOf(s[q+1])<<12)+((chars.indexOf(s[q+2])&63)<<6)+(chars.indexOf(s[q+3])&63);a[i++]=(b>>16)&255;if(i<a.length)a[i++]=(b>>8)&255;if(i<a.length)a[i++]=b&255;}return a;}
function to64(a){let out=[];for(let i=0;i<a.length;i+=3){let x=a[i],y=a[i+1]??0,z=a[i+2]??0;out.push(chars[x>>2]+chars[(x&3)<<4|y>>4]+(i+1<a.length?chars[(y&15)<<2|z>>6]:"=")+(i+2<a.length?chars[z&63]:"="));}return out.join("");}
function ascii(s){const a=new Uint8Array(s.length);for(let i=0;i<a.length;i++)a[i]=s.charCodeAt(i);return a;}
function parse(s){const a=from64(s);const k=new DataView(a.buffer);if(k.getUint32(0,true)!==0x46546c67)throw Error("not GLB");const jsonSize=k.getUint32(12,true);return {j:JSON.parse(String.fromCharCode(...a.subarray(20,20+jsonSize))), bin:a.slice(28+jsonSize)};}
function glb(j,bin){const js=ascii(JSON.stringify(j)),len=Math.ceil(js.length/4)*4,n=Math.ceil(bin.length/4)*4;const a=new Uint8Array(28+len+n),d=new DataView(a.buffer);d.setUint32(0,0x46546c67,true);d.setUint32(4,2,true);d.setUint32(8,a.length,true);d.setUint32(12,len,true);d.setUint32(16,0x4e4f534a,true);a.fill(32,20,20+len);a.set(js,20);d.setUint32(20+len,n,true);d.setUint32(24+len,0x004e4942,true);a.set(bin,28+len);return a;}

// The approved national originals supply the body cut. New facing, cape and
// seam meshes are authored over them. Vertex splits let R15 joints move
// independently without converting a concept image into a wearable claim.
const V=(x,y,z)=>[x,y,z], sub=(a,b)=>a.map((x,i)=>x-b[i]), sum=(a,b)=>a.map((x,i)=>x+b[i]), mul=(a,k)=>a.map(x=>x*k);
const dot=(a,b)=>a.reduce((r,x,i)=>r+x*b[i],0);
const cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]];
const norm=a=>mul(a,1/Math.max(1e-30,Math.hypot(...a)));
const materialTable=[
 ["ink_navy_wool", [0.025,.040,.075],0,.90],["pale_linen", [.72,.62,.42],0,.93],
 ["aged_gold_thread", [.63,.345,.074],.43,.44],["dark_lapis_facing", [.043,.070,.124],0,.82],
 ["forest_wool", [.038,.084,.040],0,.93],["olive_brocade", [.31,.229,.092],.27,.55],
 ["old_ivory_brocade", [.74,.64,.43],0,.84],["warm_black_lining", [.055,.038,.023],0,.89],
 ["rust_wool_outside", [.216,.056,.030],0,.94],["worn_rust_seams", [.335,.129,.058],0,.89],
 ["dark_rust_lining", [.087,.035,.026],0,.96],["antiqued_bronze_clasp", [.355,.168,.057],.69,.39],
 ["moss_under_tunic", [.105,.116,.061],0,.92],["dark_coal_breeches", [.056,.058,.062],0,.93],
 ["parchment_cravat", [.80,.71,.54],0,.93]
];
function sectionFor(name,node,verts){
 const left=verts.reduce((s,p)=>s+p[0],0)/verts.length<0,side=left?"Left":"Right";
 if(name.includes("cut sleeve"))return {split:1.016,up:side+"UpperArm",down:side+"LowerArm"};
 if(name.includes("sleeve facing"))return {root:side+"LowerArm"};
 if(name.includes("breeches"))return {split:.04,up:side+"UpperLeg",down:side+"LowerLeg"};
 if(name.includes("silhouette"))return {split:.827,up:"UpperTorso",down:"LowerTorso"};
 if(name.includes("deep coat facing"))return {split:.827,up:"UpperTorso",down:"LowerTorso"};
 return {root:"UpperTorso"};
}
function readAccessor(j,bin,id){
 const a=j.accessors[id],b=j.bufferViews[a.bufferView], d=new DataView(bin.buffer,bin.byteOffset,bin.byteLength);
 const fn=({5126:"getFloat32",5125:"getUint32",5123:"getUint16",5121:"getUint8"})[a.componentType];
 if(!fn)throw Error("Unsupported template accessor");
 const width=({5126:4,5125:4,5123:2,5121:1})[a.componentType], n=({SCALAR:1,VEC2:2,VEC3:3,VEC4:4})[a.type], at=(a.byteOffset??0)+(b.byteOffset??0);
 return Array.from({length:a.count},(_,i)=>Array.from({length:n},(_,k)=>d[fn](at+i*(b.byteStride??width*n)+k*width,true)));
}
function clip(poly,axis,y,above){
 let a=poly[poly.length-1], out=[];
 for(const b of poly){
  const aOk=above?a[axis]>=y:a[axis]<=y,bOk=above?b[axis]>=y:b[axis]<=y;
  if(aOk!==bOk){
   const k=(y-a[axis])/(b[axis]-a[axis]);out.push(sum(a,mul(sub(b,a),k)));
  }
  if(bOk)out.push(b);a=b;
 }
 return out;
}
function recipe(kind,base){
 const {j,bin}=parse(base);const parts=new Map();
 function part(joint,mat){
  const k=joint+"_"+mat;
  if(!parts.has(k))parts.set(k,{joint,mat,faces:[]});
  return parts.get(k).faces;
 }
 function tri(j,m,a,b,c){
  const px = p => p.map(x => Math.round(x * 1e6) / 1e6);
  const face = [px(a),px(b),px(c)], nv = cross(sub(face[1],face[0]),sub(face[2],face[0]));
  if(Math.hypot(...nv)>1.2e-8)part(j,m).push(face);
 }
 function polygon(j,m,poly){
  for(let i=1;i+1<poly.length;i++)tri(j,m,poly[0],poly[i],poly[i+1]);
 }
 function rods(j,m,path,r,segments=7){
  if(path.length<2)return;
  let rings=path.map((p,i)=>{
   const axis=norm(sub(path[Math.min(path.length-1,i+1)],path[Math.max(0,i-1)]));
   const ref=Math.abs(axis[1])>.93?[1,0,0]:[0,1,0];
   const a=norm(cross(axis,ref)), b=norm(cross(axis,a));
   return Array.from({length:segments},(_,k)=>sum(p,sum(mul(a,r*Math.cos(k*2*Math.PI/segments)),mul(b,r*Math.sin(k*2*Math.PI/segments)))));
  });
  for(let i=0;i+1<rings.length;i++)for(let k=0;k<segments;k++){
   const l=(k+1)%segments;polygon(j,m,[rings[i][k],rings[i][l],rings[i+1][l],rings[i+1][k]]);
  }
  polygon(j,m,rings[0].slice().reverse());polygon(j,m,rings.at(-1));
 }
 function fabricShell(j,m,lining,row, angleStart,angleEnd,n,fold=.012){
  const rings=row.map(([Y,rx,rz,dz],i)=>Array.from({length:n+1},(_,k)=>{
   const u=k/n,t=angleStart+(angleEnd-angleStart)*u,f=1+fold*Math.sin(19*t+i*.22)+fold*.4*Math.cos(31*t-i*.14);
   const y=Y+(i===0?.014*Math.cos(t*12):0);
   return [rx*f*Math.sin(t),y,dz-rz*f*Math.cos(t)]; 
  }));
  for(let i=0;i+1<rings.length;i++)for(let k=0;k<n;k++){
   const a=rings[i][k],b=rings[i+1][k],c=rings[i+1][k+1],d=rings[i][k+1];
   polygon(j,m,[a,b,c,d]);polygon(j,lining,[a,b,c,d].reverse().map(p=>[p[0]*.977,p[1],p[2]*.975]));
  }
  for(const at of [0,n])rods(j,lining,rings.map(row=>row[at]),.009);
  return rings;
 }
 function ell(j,m,c,size,n=18,r=9){
  const rings=Array.from({length:r+1},(_,i)=>{const t=i*Math.PI/r;return Array.from({length:n},(_,k)=>{const a=k*2*Math.PI/n;return [c[0]+size[0]*Math.sin(t)*Math.cos(a),c[1]+size[1]*Math.cos(t),c[2]+size[2]*Math.sin(t)*Math.sin(a)];});});
  for(let i=0;i<r;i++)for(let k=0;k<n;k++){const l=(k+1)%n;polygon(j,m,[rings[i][k],rings[i][l],rings[i+1][l],rings[i+1][k]]);}
 }
 function styleMat(label,mat){
  if(label.includes("breeches"))return kind==="explorer_cloak"?7:13;
  if(kind==="admiral_dress"){
   if(label.includes("linen"))return 3;
   return mat===2?2:mat===1?3:0;
  }
  if(kind==="harbor_evening")return label.includes("linen")?6:mat===2?5:4;
  if(label.includes("mantle"))return 9;
  if(label.includes("sphere"))return 11;
  if(label.includes("linen"))return 12;
  return mat===2?10:8;
 }
 for(const n of j.nodes){
  if(n.mesh===undefined)continue;
  const label=n.name.toLowerCase();
  if(kind==="explorer_cloak"&&(label.includes("facing")||label.includes("sphere")||label.includes("collar")||label.includes("mantle")))continue;
  if(n.rotation||n.matrix)throw Error("unverified template transform");
  for(const p of j.meshes[n.mesh].primitives){
   let pp=readAccessor(j,bin,p.attributes.POSITION).map(v=>{
    const a=v.map((x,i)=>x*(n.scale?.[i]??1)+(n.translation?.[i]??0));
    let y=a[1];
    if(kind==="admiral_dress"&&label.includes("silhouette")&&y<.82)y=.82+(y-.82)*1.51;
    if(kind==="harbor_evening"&&label.includes("silhouette")&&y>.80&&y<1.19)a[0]*=0.94;
    return [-a[0],y,-a[2]];
   });
   const indices=readAccessor(j,bin,p.indices).flat(), who=sectionFor(label,n,pp), m=styleMat(label,p.material??0);
   for(let i=0;i+2<indices.length;i+=3){
    const v=indices.slice(i,i+3).map(k=>pp[k]);
    if(who.root)polygon(who.root,m,v);
    else {
     // Small overlapping seam retains coverage as the elbows, waist and knees move.
     polygon(who.up,m,clip(v,1,who.split-.034,true));
     polygon(who.down,m,clip(v,1,who.split+.034,false));
    }
   }
   if(kind==="admiral_dress"&&label.startsWith("sphere")){
    const offset=(n.translation?.[1]??.80);ell("UpperTorso",2,[.105,offset,-.232],[.019,.019,.010],14,7);
   }
  }
 }
 if(kind==="admiral_dress"){
  for(const sign of [-1,1]){
   const sh=sign<0?"LeftUpperArm":"RightUpperArm", fore=sign<0?"LeftLowerArm":"RightLowerArm";
   ell(sh,2,[sign*.339,1.405,-.024],[.106,.042,.140]);
   for(let i=0;i<11;i++){
    const a=-1.35+i*.27, x=sign*(.339+.106*Math.sin(a)), z=-.024-.128*Math.cos(a);
    rods(sh,2,[[x,1.405,z],[x+sign*.011,1.372,z-.01],[x+sign*.012,1.328,z-.009]],.0055);
   }
   for(let i=0;i<3;i++){
    const y=.654+i*.026;
    const pp=Array.from({length:22},(_,i)=>{const t=i*2*Math.PI/21;return [sign*.493+.11*Math.cos(t),y,.104*Math.sin(t)];});
    rods(fore,2,pp,.007);
   }
   rods("LowerTorso",2,[[sign*.082,.83,-.229],[sign*.105,.65,-.221],[sign*.117,.43,-.231],[sign*.143,.20,-.249]],.009);
  }
  for(let k=0;k<3;k++){
   const y=.875+k*.107;
   rods("UpperTorso",2,[[-.108,y,-.227],[-.051,y-.023,-.245],[.058,y-.019,-.245],[.108,y,-.228]],.0065);
  }
 }else if(kind==="harbor_evening"){
  // Separate gold floral stitches and a gently folded ivory cravat, not admiral braid.
  for(const s of [-1,1])for(let i=0;i<8;i++){
    const y=.27+i*.138,x=s*(.29-i*.020), z=-.253+ i*.007, joint=y>.83?"UpperTorso":"LowerTorso";
    rods(joint,5,[[x,y,z],[x+s*.025,y+.024,z-.008],[x+s*.012,y+.051,z-.007],[x-s*.008,y+.041,z]],.0049);
    ell(joint,5,[x+s*.024,y+.024,z-.008],[.009,.005,.004],10,5);
  }
  for(let i=0;i<5;i++){
   const x=-.072+i*.036,lo=1.154+Math.abs(x)*.39;
   polygon("UpperTorso",14,[[x-.028,1.425,-.184],[x+.039,1.410,-.194],[x+.029,lo,-.241],[x-.031,lo+.042,-.238]]);
   rods("UpperTorso",1,[[x,1.411,-.198],[x+.005,1.332,-.215],[x+.018,lo,-.249]],.0046);
  }
 }else{
  // The cape surrounds the shoulders and hangs down the back with a true open
  // front. Upper yoke, waist drape and hood move as separate body mounts.
  const capeLo=fabricShell("LowerTorso",8,10,[[.035,.556,.365,.122],[.29,.530,.345,.102],[.54,.506,.319,.077],[.79,.476,.284,.053],[.863,.471,.280,.045]],.53,2*Math.PI-.53,64,.026);
  const capeHi=fabricShell("UpperTorso",8,10,[[.815,.473,.286,.048],[1.00,.473,.279,.038],[1.19,.481,.262,.024],[1.34,.457,.235,.015],[1.491,.295,.193,.008],[1.54,.209,.145,.003]],.54,2*Math.PI-.54,64,.022);
  const yoke=fabricShell("UpperTorso",9,10,[[1.164,.499,.285,.015],[1.304,.496,.257,.010],[1.458,.337,.194,.005],[1.539,.213,.151,.004]],.42,2*Math.PI-.42,52,.024);
  rods("LowerTorso",9,capeLo[0].map(p=>[p[0]*1.006,p[1]+.008,p[2]*1.006]),.0082);
  rods("UpperTorso",8,yoke[0].map(p=>[p[0]*1.005,p[1]+.007,p[2]*1.006]),.009);
  for(const row of [capeLo,capeHi]){
   const j=row===capeLo?"LowerTorso":"UpperTorso";
   for(const k of [0,row[0].length-1])rods(j,9,row.map(q=>q[k]),.0068);
  }
  const hood=fabricShell("Head",8,10,[[1.46,.193,.160,.019],[1.53,.245,.198,.016],[1.64,.270,.231,.017],[1.78,.265,.248,.019],[1.912,.220,.234,.024],[2.016,.112,.157,.031],[2.039,.034,.073,.036]],.80,2*Math.PI-.80,54,.021);
  for(const k of [0,hood[0].length-1])rods("Head",9,hood.map(q=>q[k]),.0108);
  for(const s of [-1,1]){
   ell("UpperTorso",11,[s*.064,1.474,-.172],[.027,.024,.012],16,8);
   rods("UpperTorso",11,[[s*.068,1.480,-.181],[s*.035,1.464,-.197],[0,1.455,-.200]],.0054);
  }
 }
 return [...parts.values()];
}
function writeGarment(parts,label){
 const j={asset:{version:"2.0",generator:"Mare approved item-box R15 detached seam garment author"},scene:0,scenes:[{nodes:[]}],nodes:[],meshes:[],materials:materialTable.map(([name,c,m,r],i)=>({name,pbrMetallicRoughness:{baseColorFactor:[...c,1],metallicFactor:m,roughnessFactor:r},doubleSided:i===8||i===9||i===10||i===14})),accessors:[],buffers:[{byteLength:0}],bufferViews:[]};
 let total=0,data=[];
 function append(a,target){
  const at=total;data.push(a);total+=a.length;let n=j.bufferViews.length;
  j.bufferViews.push({buffer:0,byteOffset:at,byteLength:a.length,target});return n;
 }
 function typed(p,mode,target,bounds=false){
  let min=[Infinity,Infinity,Infinity],max=[-Infinity,-Infinity,-Infinity];
  const raw=mode==="float"?new Uint8Array(Float32Array.from(p.flat()).buffer):new Uint8Array(Uint32Array.from(p).buffer);
  if(bounds)for(const x of p)for(let k=0;k<3;k++){min[k]=Math.min(min[k],x[k]);max[k]=Math.max(max[k],x[k]);}
  const id=j.accessors.length,x={bufferView:append(raw,target),componentType:mode==="float"?5126:5125,count:p.length,type:mode==="float"?"VEC3":"SCALAR"};
  if(bounds){x.min=min;x.max=max;}j.accessors.push(x);return id;
 }
 let tri=0, min=[Infinity,Infinity,Infinity],max=[-Infinity,-Infinity,-Infinity];
 for(const p of parts){
  if(p.faces.length===0)continue;
  const v=[],i=[],normals=[],firstNormals=[],lookup=new Map();
  // UV-less detached molds with smooth vertex normals; trim and cloth stay
  // separate PBR materials even if the importer regroups meshes by part.
  for(const face of p.faces){
   const nv=cross(sub(face[1],face[0]),sub(face[2],face[0]));
   for(const x of face){
    for(let c=0;c<3;c++){if(!Number.isFinite(x[c]))throw Error("non-finite");min[c]=Math.min(min[c],x[c]);max[c]=Math.max(max[c],x[c]);}
    const k=x.map(a=>Math.round(a*1000000)).join(",");
    let id=lookup.get(k);
    if(id===undefined){id=v.length;lookup.set(k,id);v.push(x);normals.push([0,0,0]);firstNormals.push(nv);}
    normals[id]=sum(normals[id],nv);i.push(id);
   }
  }
  const attribute={POSITION:typed(v,"float",34962,true),NORMAL:typed(normals.map((n,i)=>norm(Math.hypot(...n)>1e-8?n:firstNormals[i])),"float",34962)};
  const name="wardrobe_"+p.joint+"_"+materialTable[p.mat][0];
  const idx=j.meshes.length;j.scenes[0].nodes.push(j.nodes.length);j.nodes.push({name,mesh:idx});
  j.meshes.push({name,primitives:[{attributes:attribute,indices:typed(i,"index",34963),material:p.mat,mode:4}]});
  tri+=i.length/3;
 }
 if(tri>29000||j.meshes.length>45)throw Error("wearable detailed source exceeds authored budget");
 const bin=new Uint8Array(total);let cursor=0;for(const a of data){bin.set(a,cursor);cursor+=a.length;}j.buffers[0].byteLength=bin.length;
 return {b64:to64(glb(j,bin)),meta:{triangles:tri,meshes:j.nodes.length,anchors:[...new Set(parts.map(p=>p.joint))],bounds:[min,max],frame:{bodyBottom:-.28,bodyTop:1.54},usedMaterials:[...new Set(parts.map(p=>materialTable[p.mat][0]))]}};
}

const plans=[["admiral_dress","france"],["harbor_evening","venice"],["explorer_cloak","denmark"]];
for(const [id,source] of plans){
 const path=new URL("../national-v2/garments/",import.meta.url);
 const old=await readFile(new URL(source+".glb",path));
 const out=writeGarment(recipe(id,old.toString("base64")),id);
 await writeFile(new URL("itembox-"+id.replaceAll("_","-")+".glb",path),Buffer.from(out.b64,"base64"));
 console.log(id,JSON.stringify(out.meta));
}
