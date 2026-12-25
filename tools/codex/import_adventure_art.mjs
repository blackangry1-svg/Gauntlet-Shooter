/**
 * Deterministic import of reviewed Gauntlet RGB sheets. Requires Node 20+ and ImageMagick 7.
 * Preview masks first; only the named, approved sources can be packed into the game.
 * No source or existing .import file is rewritten.
 */
import { readFileSync, writeFileSync, mkdirSync, existsSync } from 'node:fs'
import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import assert from 'node:assert/strict'

const root = join(dirname(fileURLToPath(import.meta.url)), '../..')
const work = join(root,'.codex-local/aether/inspection')
const library = join(root,'godot/assets')
const production = join(library,'atlas')
const characters = ["magister_of_glass","stonehart_regent","abbess_of_the_tide","bellows_wyrm","roc_of_the_broken_sky","thornbound_revenant","cave_spider","moss_troll","barrow_knight","mire_hag","frost_wraith","ember_imp","ash_zealot","storm_gargoyle","tempest_harpy","rune_sentinel","mirror_duelist"]
// Horizontal breakpoints are reviewed per wrist, not fractions of an assumed four-cell image.
// Each point is [source Y, separating X]. The sword's swing runs behind its raised pose.
const arms = {
  driftwood: [2172,724,[[[0,624]],[[0,953],[335,994],[550,1100],[724,1172]],[[0,1641]]]],
  broadsword: [1983,793,[[[0,483]],[[0,1030],[115,963],[213,886],[410,934],[670,1055],[793,1060]],[[0,1570],[460,1598],[793,1598]]]],
  shield: [2172,724,[[[0,724]],[[0,1448]]]],
  bow: [2172,724,[[[0,506]],[[0,1086]],[[0,1630]]]],
  spear: [2048,768,[[[0,512]],[[0,1024]],[[0,1536]]]],
  staff: [2172,724,[[[0,499],[343,500],[535,558],[724,558]],[[0,968],[366,967],[510,1100],[724,1110]],[[0,1666]]]]
}
const allowed = [...characters, ...Object.keys(arms)]
const chosen = process.argv.slice(2).filter(key => !key.startsWith('--'))
const publish = process.argv.includes('--publish')
const outputs = publish ? production : work
const clamp = (x,a,b) => Math.max(a,Math.min(x,b))
const median = values => [...values].sort((a,b) => a-b)[Math.floor(values.length/2)]
const digest = bytes => createHash('sha256').update(bytes).digest('hex')
const im = (args,input) => execFileSync('magick',args,{input,maxBuffer:64*1024*1024,windowsHide:true})
mkdirSync(work,{recursive:true})
mkdirSync(outputs,{recursive:true})

function prepare(source, w, h) {
  const size = String(im(['identify','-format','%wx%h',source]))
  assert.equal(size,w+'x'+h)
  if(source.endsWith('driftwood_source_v1.png')) {
    const rgba=im([source,'-depth','8','rgba:-'])
    assert.equal(rgba.length,w*h*4)
    const mask=Buffer.alloc(w*h)
    for(let i=0;i<w*h;i++)mask[i]=rgba[i*4+3]
    return {mask,rgba,background:'native-alpha'}
  }
  const rgb = im([source,'-alpha','off','-depth','8','rgb:-'])
  assert.equal(rgb.length,w*h*3)
  const rgba = Buffer.alloc(w*h*4)
  const mask = Buffer.alloc(w*h)
  for(let i=0;i<w*h;i++) {
    let r=rgb[i*3], g=rgb[i*3+1], b=rgb[i*3+2]
    const high = Math.max(r,b), spill=g-high
    let opacity = 1-clamp((spill-22)/148,0,1)
    opacity *= opacity*(3-2*opacity)
    if (g>191 && high<98 || opacity<0.08) continue
    if (spill>14) {
      // Demultiply the edge from the measured green screen, then neutralise excess green.
      const weight = clamp((spill-14)/210,0,0.77)
      r=clamp((r-19*weight)/(1-weight),0,255)
      b=clamp((b-19*weight)/(1-weight),0,255)
      g=clamp(Math.min((g-241*weight)/(1-weight),Math.max(r,b)+6),0,255)
    }
    rgba[4*i]=Math.round(r)
    rgba[4*i+1]=Math.round(g)
    rgba[4*i+2]=Math.round(b)
    mask[i]=rgba[4*i+3]=Math.round(opacity*255)
  }
  return {rgba,mask,background:[...rgb.subarray(0,3)]}
}

// Find a low-energy gutter between the reviewed bands. A seam may bend around a weapon
// tip. Pixels on touching frames are recorded for review instead of assumed to be blank.
function seam(length, center, radius, alpha) {
  const width=radius*2+1
  const offsets=new Int8Array(width*length)
  let last = new Float64Array(width), next = new Float64Array(width)
  for(let i=0;i<length;i++) {
    for(let j=0;j<width;j++) {
      const p=center+j-radius
      let k=j, best=last[j]
      for(let q=Math.max(0,j-2); q<=Math.min(width-1,j+2);q++) {
        const cost=last[q]+Math.abs(q-j)*0.35
        if(cost<best) {best=cost; k=q}
      }
      const touch = alpha(i,p) + alpha(i,p-1)
      const margin = alpha(i,p+1) + alpha(i,p-2)
      next[j]=best+touch*0.65+margin*0.02+(j-radius)**2*0.0018
      offsets[i*width+j]=k-j
    }
    ;[last,next]=[next,last]
  }
  let k=last.indexOf(Math.min(...last))
  const points = new Int16Array(length)
  for(let i=length-1;i>=0;i--) {
    points[i]=center+k-radius
    k+=offsets[i*width+k]
  }
  return points
}

function interpolate(points,y) {
  for(let j=1;j<points.length;j++) {
    const [lo,a]=points[j-1], [hi,b]=points[j]
    if(y<=hi) return Math.round(a+(y-lo)*(b-a)/(hi-lo))
  }
  return points.at(-1)[1]
}

function segments(mask,w,h,n,weapon) {
  const rows=weapon?1:6
  const cell = new Uint8Array(w*h)
  if(weapon) {
    for(let y=0;y<h;y++) {
      const cuts=weapon[2].map(line=>interpolate(line,y))
      let frame=0
      for(let x=0;x<w;x++) {
        if(x>=cuts[frame])frame++
        cell[y*w+x]=frame
      }
    }
    return cell
  }
  const bands=Array.from({length:rows-1},(_,j)=>seam(w,209*(j+1),32,(x,y)=>mask[y*w+x]))
  for(let x=0;x<w;x++) {
    let band=0
    for(let y=0;y<h;y++) {
      if(band<bands.length && y>=bands[band][x])band++
      cell[y*w+x]=band
    }
  }
  for(let band=0;band<rows;band++) {
    const y0=Math.max(0,band*209-32), y1=Math.min(h,(band+1)*209+32)
    const cuts=Array.from({length:n-1},(_,c)=>seam(y1-y0,(c+1)*209,40,(i,x)=>{
      const index=(i+y0)*w+x
      return cell[index]===band ? mask[index] : 0
    }))
    for(let y=y0;y<y1;y++){
      let c=0
      for(let x=0;x<w;x++) {
        if(c<cuts.length && x>=cuts[c][y-y0])c++
        const i=y*w+x
        if(cell[i]===band) cell[i]=100+band*n+c
      }
    }
  }
  for(let i=0;i<cell.length;i++){
    assert(cell[i]>=100)
    cell[i]-=100
  }
  return cell
}

// Preserve islands of sparks, straps and hair. Reject dust and fringe fragments.
function components(mask,cell,w,h,count) {
  const queue=new Int32Array(w*h), seen=new Uint8Array(w*h)
  const list=Array.from({length:count},()=>[])
  for(let i=0;i<w*h;i++) {
    if(!mask[i]||seen[i])continue
    let first=0,last=1,ink=0
    queue[0]=i
    seen[i]=1
    while(first<last) {
      const p=queue[first++], x=p%w
      ink+=mask[p]
      for(let j=-1;j<=1;j++)for(let k=-1;k<=1;k++) {
        const q=p+j*w+k
        if (x+k<0||x+k>=w||!mask[q]||seen[q]||cell[q]!==cell[i])continue
        seen[q]=1
        queue[last++]=q
      }
    }
    if (last<5||ink<800) {
      for(let j=0;j<last;j++) mask[queue[j]]=0
    } else list[cell[i]].push(last)
  }
  return list
}

function analyse(mask,cell,w,h,count) {
  const parts=components(mask,cell,w,h,count)
  const boxes=parts.map(p=>({l:w,r:0,t:h,b:0,n:0,parts:p.length,seams:0}))
  for(let i=0;i<w*h;i++) {
    if(!mask[i])continue
    const x=i%w,y=Math.floor(i/w),box=boxes[cell[i]]
    box.l=Math.min(box.l,x);box.r=Math.max(box.r,x)
    box.t=Math.min(box.t,y);box.b=Math.max(box.b,y)
    box.n++
    if(mask[i]>150 && ((x+1<w && mask[i+1]>150 && cell[i]!==cell[i+1]) ||
        (y+1<h && mask[i+w]>150 && cell[i]!==cell[i+w])))box.seams++
  }
  for(const box of boxes)assert(box.n>400,'empty frame '+JSON.stringify(box))
  return boxes
}

function registrations(boxes,n,weapon,h) {
  const origins=[]
  let scale=1
  if(weapon) {
    for(const box of boxes) {
      const long=Math.max(box.r-box.l+1,h-box.t)
      scale=Math.min(scale,248/long)
      origins.push({x:Math.floor((box.l+box.r+1)*0.5),y:h})
    }
  } else {
    // Each row shares one ground line. Individual feet, flight and collapse never drive alignment.
    for(let row=0;row<6;row++) {
      const samples=boxes.slice(row*n,row*n+n)
      const ground=median(samples.map(b=>b.b))+1
      for(let c=0;c<n;c++) {
        const b=samples[c], x=c*209+104, y=ground
        origins.push({x,y})
        scale=Math.min(scale,124/Math.max(x-b.l,b.r+1-x),220/(y-b.t),28/Math.max(1,b.b+1-y))
      }
    }
  }
  return {origins,scale}
}

// Review the duelist along the actual rapier axis. The slim, swept points cross the
// nominal columns above the neighbouring cloaks. Protect each blade as a single object.
function protectBlades(cell,w,mask) {
  const lines = [
    [12,159,112,231,119], [13,379,110,429,114], [14,583,106,645,124],
    [18,212,54,299,55], [19,417,56,505,58], [20,622,53,709,49],
    [21,800,71,889,68], [22,996,81,1089,79]
  ]
  for(const [frame,x0,y0,x1,y1] of lines) {
    const row=209*Math.floor(frame/6)
    for(let x=x0;x<=x1;x++) {
      const center=Math.round(row+y0+(x-x0)*(y1-y0)/(x1-x0))
      for(let y=center-3;y<=center+3;y++) {
        const k=y*w+x
        if(mask[k])cell[k]=frame
      }
    }
  }
}

// The source's breath covers the next wing in four poses. Keep the two complete
// end poses and hold the open jaw during the live projectile volley.
const holds = {
  bellows_wyrm: {19:18,20:18,21:18,22:23},
  mirror_duelist: {13:12,14:15}
}

function pack(key,source,cell,mask,boxes,w,h,n,weapon) {
  const {origins,scale}=registrations(boxes,n,weapon,h)
  const height=weapon?256:1536, width=n*256
  const buffer = Buffer.alloc(width*height*4)
  const rgba = new Float32Array(width*height*4)
  const bottom=weapon?256:224
  for(let i=0;i<mask.length;i++) {
    if(!mask[i]) continue
    const id=cell[i], base=origins[id], c=id%n, r=Math.floor(id/n)
    const u=128+(i%w-base.x)*scale, v=bottom+(Math.floor(i/w)-base.y)*scale
    const ux=u+scale, vy=v+scale
    // Area integration in associated alpha, confined to the subject's own cell.
    for(let y=Math.floor(v);y<vy;y++) for(let x=Math.floor(u);x<ux;x++) {
      const dx=Math.min(x+1,ux)-Math.max(x,u),dy=Math.min(y+1,vy)-Math.max(y,v)
      if(dx*dy<0.00001)continue
      assert(x>=1&&x<255&&y>=1&&y<=(weapon?255:254),'unsafe registration '+id+' '+x+','+y)
      const j=((r*256+y)*width+c*256+x)*4
      const a=dx*dy*mask[i]
      for(let k=0;k<3;k++)rgba[j+k]+=a*source[4*i+k]
      rgba[j+3]+=a
    }
  }
  for(let i=0;i<buffer.length;i+=4) {
    const a=rgba[i+3]
    if(a<11)continue
    for(let k=0;k<3;k++)buffer[i+k]=Math.round(rgba[i+k]/a)
    buffer[i+3]=clamp(Math.round(a),0,255)
  }
  for(const [to,from] of Object.entries(holds[key]||{})) {
    for(let line=0;line<256;line++) {
      const offset=i=>((Math.floor(i/n)*256+line)*width+(i%n)*256)*4
      buffer.copy(buffer,offset(Number(to)),offset(from),offset(from)+1024)
    }
  }
  const packed=im(['-size',width+'x'+height,'-depth','8','rgba:-','-strip','-define','png:compression-level=9','png32:-'],buffer)
  return {packed,origins,scale}
}

function convert(key) {
  assert(allowed.includes(key),'not in the reviewed roster')
  const weapon=arms[key],n=weapon?weapon[2].length+1:6, count=weapon?n:36
  const [w,h]=weapon||[1254,1254]
  const source=join(library,weapon?'weapons':'sprites',key+'_source_v'+(key==='shield'?2:1)+'.png')
  const {mask,rgba,background}=prepare(source,w,h)
  const cell=segments(mask,w,h,n,weapon)
  if(key==="mirror_duelist")protectBlades(cell,w,mask)
  const boxes=analyse(mask,cell,w,h,count)
  const {packed,origins,scale}=pack(key,rgba,cell,mask,boxes,w,h,n,weapon)
  const seams=boxes.map((b,i)=>[i,b.seams]).filter(p=>p[1])
  const report={key,width:w,height:h,background,source:digest(readFileSync(source)),atlas:digest(packed),scale,origins,boxes,seams,holds:holds[key]||{}}
  const name=key+'.png', path=join(outputs,name)
  if(publish) {
    assert(existsSync(join(work,name)),'review the preview first')
    const receipt=JSON.parse(readFileSync(join(work,key+'.json'),'utf8'))
    assert.equal(receipt.atlas,report.atlas,'candidate changed')
    assert.equal(receipt.source,report.source,'source changed')
    assert.equal(digest(readFileSync(join(work,name))),report.atlas,'preview changed')
  } else {
    writeFileSync(join(work,key+'_mask.png'),im(['-size',w+'x'+h,'-depth','8','gray:-','-strip','png:-'],mask))
    writeFileSync(join(work,key+'.json'),JSON.stringify(report,null,2)+'\n')
  }
  writeFileSync(path,packed)
  console.log(key,Math.round(scale*1000)/1000,packed.length,JSON.stringify(seams))
}
for(const key of chosen.length?chosen:allowed) convert(key)
