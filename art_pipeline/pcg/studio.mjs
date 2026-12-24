import {render,layout,sheets} from '../knight_pixels.mjs';
import {bones,slots,rad} from './rig.mjs';
const $=id=>document.getElementById(id);
const {project:initial,rooms,hasDraft,tuning}=await (await fetch('/project')).json();
let project=initial, clip='run', n=4, room='sky_belfry', selected=-1, category=0;
let playing=false, zoom=1, pan=[0,0], drag, clipboard, dirty=false, revision=0;
const titles=[
    '待机 奔跑 起跳 下落 落地 二段跳 冲刺 贴墙 攀爬 荡绳 受击 倒地 交互 拾取 挥锤 翻窗 起舞 鞠躬 横移 拉杆 登阶 翻上平台 邀舞 滑步 领舞 回旋 摇摆 起跑 刹停',
    '横斩 空中斩 敲钟 上挑 突刺 架势横斩 低扫 重劈 五连·一 五连·二 五连·三 五连·四 五连·终 蓄力斩 拔剑连击',
    '蓄力 格挡 受挡 弹反 收剑 持剑蓄力 持剑格挡'
].map(row=>row.split(' '));
const names={}, items={}, cache=new Map(), history=[], future=[];
const count=()=>layout(clip).count;
const opts=()=>project.clips[clip]||{};
const active=()=>project.clips[clip]??={keys:{}};
const isOn=id=>$(id).classList.contains('on');
const toggle=id=>$(id).classList.toggle('on');
const pad=i=>String(i).padStart(2,'0');
const clamp=(x,min,max)=>Math.max(min,Math.min(max,x));
const clean=x=>Math.round(x*100)/100;
const make=(tag,cls,parent)=>{const el=document.createElement(tag);el.className=cls;parent?.append(el);return el;};
function choices(id,values) {
    for(const [key,title] of Object.entries(values)) $(id).add(new Option(title,key));
}
let timer;
function notice(message) {
    $('toast').textContent=message; $('toast').hidden=false;
    clearTimeout(timer); timer=setTimeout(()=>$('toast').hidden=true,4200);
}
$('status').textContent=hasDraft?'已载入本地草稿':'已载入游戏配置';
choices('bone',bones); choices('slot',slots);
for(const [key,r] of Object.entries(rooms).sort(([a],[b])=>a==='sky_belfry'?-1:b==='sky_belfry'?1:a.localeCompare(b)))
    $('room').add(new Option(r.label+'  ·  '+key,key));
$('room').value=room;
const bg=new Image();
function scene() {
    room=$('room').value;
    bg.src='/bg/'+rooms[room].bg+'.png';
    sync(); draw();
}
bg.onload=()=>draw();
$('room').onchange=()=>{$('back').classList.add('on');scene();};

function setPlay(value) {
    playing=value;
    $('play').textContent=value?'Ⅱ 暂停':'▶ 播放';
    previous=performance.now();
}
function snapshot() {
    // Image strings are immutable and shared between history entries.
    return {clip,n,selected,room,p:{version:1,clips:structuredClone(project.clips),scales:{...project.scales},layers:project.layers.map(l=>({...l}))}};
}
function begin() {
    setPlay(false);
    history.push(snapshot());
    if(history.length>60) history.shift();
    future.length=0;
}
function changed(refresh=true) {
    dirty=true; revision++;
    $('status').textContent='有未保存修改';
    $('report').textContent='';
    $('undo').disabled=!history.length; $('redo').disabled=!future.length;
    if(refresh) {cache.clear();timeline();}
    sync();draw();
}
function restore(from,to) {
    if(!from.length) return;
    setPlay(false); to.push(snapshot());
    const state=from.pop();
    project=state.p;selected=state.selected;$('room').value=state.room;
    choose(state.clip,state.n);scene();layers();changed();
}
$('undo').onclick=()=>restore(history,future);
$('redo').onclick=()=>restore(future,history);
$('undo').disabled=$('redo').disabled=true;
window.onbeforeunload=e=>{if(dirty){e.preventDefault();e.returnValue=true;}};
async function save(apply=false) {
    const rev=revision;
    $('save').disabled=$('apply').disabled=true;
    $('status').textContent=apply?'正在生成图集…':'正在保存…';
    try {
        const result=await (await fetch(apply?'/apply':'/draft',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(project)})).json();
        if(!result.ok) throw Error(result.error);
        if(rev===revision) dirty=false;
        $('status').textContent=dirty?'有未保存修改':apply?'已应用到游戏':'草稿已保存';
        notice(apply?'已应用。等 Godot 导入完成后，重新运行游戏。':'草稿已保存在本机，下次打开自动载入。');
    } catch(e) {
        $('status').textContent=apply?'应用失败':'保存失败'; notice(e.message);
    } finally {$('save').disabled=$('apply').disabled=false;}
}
$('save').onclick=()=>save();
$('apply').onclick=()=>{setPlay(false);$('confirm').showModal();};
$('cancel').onclick=()=>$('confirm').close();
$('publish').onclick=()=>{$('confirm').close();save(true);};

const versions=$('snapshots');
$('versions').onclick=()=>{setPlay(false);versions.showModal();};
versions.onclick=async e=>{
    const {load,save}=e.target.dataset, slot=load||save;
    if(!slot || versions.inert) return;
    const title=slot==='initial'?'初版':'改版';
    const info=$('versionStatus');
    versions.inert=true;
    versions.oncancel=event=>event.preventDefault();
    try {
        if(save) {
            const headers={'Content-Type':'application/json','If-None-Match':'*'};
            const options={method:'POST',headers,body:JSON.stringify(project)};
            let res=await fetch('/'+slot,options);
            if(res.status===409) {
                if(!window.confirm('确认用当前角色工程覆盖'+title+'？')) return;
                delete headers['If-None-Match'];
                res=await fetch('/'+slot,options);
            }
            if(!res.ok) throw Error((await res.json()).error);
            info.textContent=title+'已保存。草稿保持原样。';
        } else {
            const data=await (await fetch('/'+slot)).json();
            if(!data.project) throw Error(data.error);
            begin();
            project=data.project;
            selected=-1;
            layers();changed();
            $('status').textContent=title+' · 尚未写入草稿';
            info.textContent='已载入'+title+'，可撤销切换。';
            versions.close();
        }
    } catch(error) {info.textContent=error.message;}
    finally {versions.inert=false;versions.oncancel=null;}
};

function cell(id,i,p) {
    const data=render(id,i,p);
    const canvas=make('canvas','');
    canvas.width=data.w;canvas.height=data.h;
    canvas.getContext('2d').putImageData(new ImageData(data.pixels,data.w,data.h),0,0);
    return {...data,canvas};
}
function at(i) {
    if(!cache.has(i)) cache.set(i,cell(clip,i,project));
    return cache.get(i);
}
function thumb(parent,data,w,h) {
    const c=make('canvas','',parent);c.width=w;c.height=h;
    const ctx=c.getContext('2d');ctx.imageSmoothingEnabled=false;
    const scale=Math.min(h/105,w/75);
    ctx.drawImage(data.canvas,w/2-data.fx*scale,h-2-data.fy*scale,data.w*scale,data.h*scale);
}
sheets.forEach((s,g)=>s.rows.forEach((id,i)=>{
    names[id]=titles[g][i];
    const b=items[id]=make('button','item',$('list'));
    b.dataset.category=g>0?2:([12,13,14,16,17,19,22,23,24,25,26].includes(i)?3:1);
    thumb(b,cell(id,g===1?15:Math.floor(s.count*.33),{}),48,48);
    const label=make('div','',b);
    make('b','',label).textContent=names[id];
    make('small','',label).textContent=id;
    make('span','len',b).textContent=s.count+' F';
    b.onclick=()=>choose(id,0);
}));
function filter() {
    const term=$('search').value.trim().toLowerCase();
    let total=0;
    for(const [id,item] of Object.entries(items)) {
        const show=(!category||category===+item.dataset.category)&&(names[id]+id).includes(term);
        item.style.display=show?'':'none'; if(show) total++;
    }
    $('total').textContent=total+' 个预设';
}
$('search').oninput=filter;
[...$('categories').children].forEach((b,i)=>b.onclick=()=>{
    $('categories').children[category].classList.remove('on');category=i;b.classList.add('on');filter();
});
function choose(id,i) {
    setPlay(false);
    items[clip].classList.remove('on'); clip=id; n=i;
    items[id].classList.add('on');
    $('title').textContent=names[clip];$('clipId').textContent=clip;
    $('report').textContent='';
    $('fxLabel').style.display=layout(clip)===sheets[1]?'':'none';
    cache.clear();timeline();sync();draw();
}
let timelineTimer;
function timeline() {
    clearTimeout(timelineTimer);
    // Scrubbing a slider only repaints the active frame until the pointer settles.
    if(drag) {timelineTimer=setTimeout(timeline,100);return;}
    $('timeline').replaceChildren();
    for(let i=0;i<count();i++) {
        const d=at(i), b=make('button','frame',$('timeline'));
        b.onclick=()=>seek(i);
        b.classList.toggle('bad',d.overflow);
        const hit=i===15&&layout(clip)===sheets[1];
        const layer=Object.keys(opts().paint?.[i]||{}).length||project.layers.some(l=>l.clip===clip&&l.frame===i&&!l.hidden);
        make('span','',b).textContent=pad(i);
        thumb(b,d,62,82);
        make('i','',b).textContent=(hit?'✦':'')+(opts().keys?.[i]?'◆':'')+(layer?'■':'');
        b.title='F'+i+(hit?' · 游戏命中帧':'')+(d.overflow?' · 超出图集':'');
    }
}
function seek(i,stop=true) {
    if(stop) setPlay(false);
    n=(i+count())%count();sync();draw();
}
$('prev').onclick=()=>seek(n-1);$('next').onclick=()=>seek(n+1);
$('play').onclick=()=>{if(!playing&&n===count()-1) seek(0); setPlay(!playing);};
$('loop').onclick=()=>toggle('loop');
let previous=performance.now();
function tick(time) {
    if(playing) {
        const ms=1000/parseInt($('fps').value), steps=Math.floor((time-previous)/ms);
        if(steps>0) {
            previous+=steps*ms;
            if(n+steps>=count()&&!isOn('loop')) seek(count()-1);
            else seek(n+steps,false);
        }
    }
    requestAnimationFrame(tick);
}
$('check').onclick=()=>{
    setPlay(false);
    const bad=[], grips=[], feet=[];
    const grounded=['idle','land','guard','guard_ready','charge','charge_ready','sheathe','interact','bow'].includes(clip);
    const bottom=([ankle,toe])=>{
        const c=(toe[0]-ankle[0])/10,s=(toe[1]-ankle[1])/10;
        return Math.round(ankle[1]+Math.max(10*s,-4*s)+3*c)+1;
    };
    for(let i=0;i<count();i++) {
        const d=at(i);
        if(d.overflow) bad.push(i);
        if(grounded) {
            const height=Math.max(bottom(d.rig.foot),bottom(d.rig.farFoot));
            if(height>1 || height< -1) feet.push(i);
        }
        if(clip==='swing'&&Math.hypot(d.sockets.farHand[0][0],d.sockets.farHand[0][1]+61)>1) grips.push(i);
    }
    const msg=bad.length?'越界 '+bad.length+' 帧 · F'+bad[0]:grips.length?'握点偏离 · F'+grips[0]:
        feet.length?'检查脚底与地面 · F'+feet[0]:count()+' 帧边界正常'+(layout(clip)===sheets[1]?' · F15 命中':'');
    $('report').textContent=msg;
    $('report').classList.toggle('warn',!!(bad.length+grips.length+feet.length));
    notice(msg);
    if(bad.length||grips.length||feet.length) seek(bad[0]??grips[0]??feet[0]);
    else if(layout(clip)===sheets[1]) seek(15);
};
$('export').onclick=()=>{
    const {w,h,fx,fy}=layout(clip), strip=make('canvas','');
    strip.width=count()*w;strip.height=h;
    for(let i=0;i<count();i++) {
        if(at(i).overflow) {seek(i);notice('F'+i+' 超出图集边界，请先调整。');return;}
        strip.getContext('2d').drawImage(at(i).canvas,i*w,0);
    }
    const a=make('a','');a.download=clip+'_'+w+'x'+h+'_pivot'+fx+'-'+fy+'.png';
    a.href=strip.toDataURL();a.click();
};

function slider(parent,name,min,max,step,edit,redraw=true) {
    const label=make('label','slider',$(parent));
    make('span','',label).textContent=name;
    const range=make('input','',label), number=make('input','',label);
    range.type='range';number.type='number';
    for(const input of [range,number]) {
        Object.assign(input,{min,max,step});
        input.setAttribute('aria-label',name);
    }
    let moving=false;
    range.oninput=()=>{
        if(!moving) {begin();moving=true;}
        edit(+range.value);number.value=range.value;
        if(redraw) {
            cache.clear();clearTimeout(timelineTimer);
            timelineTimer=setTimeout(()=>{timeline();sync();},90);
        }
        changed(false);
    };
    range.onchange=()=>{moving=false;};
    number.onchange=()=>{begin();edit(clamp(+number.value,min,max));changed(redraw);};
    return v=>{range.value=number.value=clean(v);};
}
function putKey(values) {
    active().keys??={};
    active().keys[n]={...values};
}
function setPose(name,value) {putKey({...at(n).edit,[name]:value});}
const angle=slider('poseControls','角度 °',-180,180,1,v=>setPose($('bone').value,v));
const px=slider('poseControls','水平 X',-64,64,1,v=>setPose('x',v));
const py=slider('poseControls','垂直 Y',-64,64,1,v=>setPose('y',v));
const size=slider('sizeControl','比例 %',50,200,1,v=>project.scales[room]=v/100,false);
$('bone').onchange=()=>{setPlay(false);$('rig').classList.add('on');sync();draw();};
$('key').onclick=()=>{begin();putKey(at(n).edit);changed();};
$('deleteKey').onclick=()=>{begin();delete active().keys[n];changed();};
$('copy').onclick=()=>{clipboard={...at(n).edit};$('paste').disabled=false;notice('已复制当前姿势的骨骼修正值');};
$('paste').onclick=()=>{begin();putKey(clipboard);changed();};
$('resetClip').onclick=()=>{begin();const {paint}=opts();project.clips[clip]={keys:{},paint};changed();};
$('mode').onchange=()=>{begin();active().mode=$('mode').value;changed();};
$('hideFX').onchange=()=>{begin();active().hideFX=$('hideFX').checked;changed();};
function sync() {
    for(const [i,b] of [...$('timeline').children].entries()) b.classList.toggle('on',i===n);
    $('counter').textContent=pad(n)+' / '+(count()-1);
    $('paintFrame').textContent='F'+pad(n);
    const correction=at(n).edit, keyed=!!opts().keys?.[n];
    $('mode').value=opts().mode||'smooth';
    $('keyState').textContent=keyed?'◆  关键帧':Object.keys(correction).length?'插值帧':'预设帧';
    $('deleteKey').disabled=!keyed;$('key').disabled=keyed;
    $('hideFX').checked=!!opts().hideFX;
    angle(correction[$('bone').value]||0);px(correction.x||0);py(correction.y||0);
    size(project.scales[room]*100);
    $('height').textContent='站高约 '+Math.round(96*project.scales[room])+' px';
}
function tab(art) {
    $('poseTab').classList.toggle('on',!art);$('artTab').classList.toggle('on',art);
    $('artBox').hidden=!art;$('poseBox').hidden=art;
    if(art) layers();else setTool('');
}
$('poseTab').onclick=()=>tab(false);
$('artTab').onclick=()=>tab(true);
const layer=()=>project.layers[selected];
const offsets=['x','y','rotation','scale'].map((k,i)=>slider('artControls',['水平 X','垂直 Y','旋转 °','缩放 %'][i],
    i===3?1:-180,i===3?600:180,1,v=>{
        const l=layer();
        l[k]=i===3?Math.min(v/100,512/Math.max(l.w,l.h)):v;
        if(i===3) offsets[3](l.scale*100);
    }));
function layers() {
    $('layers').replaceChildren();
    $('layerCount').textContent=project.layers.length||'';
    project.layers.forEach((l,i)=>{
        const b=make('button','layer',$('layers'));b.classList.toggle('on',i===selected);
        make('span','',b).textContent=(l.hidden?'○ ':'')+l.name;
        make('small','',b).textContent=l.clip?names[l.clip]+(l.frame==null?'':' F'+l.frame):'全部';
        b.onclick=()=>{
            selected=i; setPlay(false);
            if(l.clip) choose(l.clip,l.frame??(l.clip===clip?n:0));
            layers();
        };
    });
    const l=layer();$('properties').hidden=!l;
    if(!l) return;
    $('slot').value=l.slot;$('scope').value=!l.clip?'all':l.frame==null?'clip':'frame';
    $('replaceLabel').style.display=['root','head','wrist'].includes(l.slot)?'':'none';
    $('replaceText').textContent=({root:'替换整帧',head:'替换原头部',wrist:'替换手持武器'})[l.slot]||'';
    $('replace').checked=l.replace;
    $('visibility').textContent=l.hidden?'显示图层':'隐藏图层';
    [l.x,l.y,l.rotation,l.scale*100].forEach((v,i)=>offsets[i](v));
}
function editLayer(fn) {begin();fn(layer());layers();changed();}
$('slot').onchange=()=>editLayer(l=>{l.slot=$('slot').value;l.replace=false;});
$('scope').onchange=()=>editLayer(l=>{
    l.clip=$('scope').value==='all'?null:clip;l.frame=$('scope').value==='frame'?n:null;
});
$('visibility').onclick=()=>editLayer(l=>l.hidden=!l.hidden);
$('replace').onchange=()=>editLayer(l=>l.replace=$('replace').checked);
$('remove').onclick=()=>editLayer(()=>{project.layers.splice(selected,1);selected=Math.min(selected,project.layers.length-1);});
$('import').onclick=()=>{setPlay(false);$('file').click();};
$('file').onchange=async()=>{
    const files=[...$('file').files].sort((a,b)=>a.name.localeCompare(b.name,undefined,{numeric:true}));
    $('file').value='';
    if(!files.length) return;
    if(files.length>count()-n||files.length+project.layers.length>64)
        return notice('请检查剩余帧数。每个工程最多 64 个图层。');
    const start=n,id=clip, added=[];
    try {
        for(const f of files) {
            const img=await createImageBitmap(f);
            const ratio=Math.min(1,512/Math.max(img.width,img.height));
            const c=make('canvas',''),w=c.width=Math.max(1,Math.round(img.width*ratio)),h=c.height=Math.max(1,Math.round(img.height*ratio));
            const ctx=c.getContext('2d');ctx.drawImage(img,0,0,w,h);img.close();
            const pixels=ctx.getImageData(0,0,w,h).data;
            let bytes='';
            for(let j=0;j<pixels.length;j+=8192) bytes+=String.fromCharCode(...pixels.subarray(j,j+8192));
            const seq=files.length>1, native=w===layout(id).w&&h===layout(id).h;
            const slot=seq||native?'root':$('bone').value;
            const scale=native?1:Math.min(1,(seq?94:28)/Math.max(w,h));
            added.push({name:f.name,w,h,rgba:btoa(bytes),slot,scale,rotation:0,
                x:native?w/2-layout(id).fx:0,y:native?h/2-layout(id).fy:seq?-h*scale/2:0,
                replace:seq||native,clip:id,frame:start+added.length});
        }
        if([...project.layers,...added].reduce((a,b)=>a+b.rgba.length,0)>23*1024*1024) throw Error('素材过大，请缩小后再导入。');
        begin();selected=project.layers.length;project.layers.push(...added);
        choose(id,start); layers();changed();notice('已导入 '+added.length+' 张图片');
    } catch(e) {notice('导入失败 · '+e.message);}
};

const view=$('view'), ctx=view.getContext('2d');
let scale=1,sign=1,ox=0,oy=0;
function point([x,y]) {return [ox+x*scale*sign,oy+y*scale];}
function line(a,b,color,width=1) {
    ctx.strokeStyle=color;ctx.lineWidth=width;ctx.beginPath();ctx.moveTo(...a);ctx.lineTo(...b);ctx.stroke();
}
function joint(p,fill,r) {
    ctx.beginPath();ctx.arc(...point(p),r,0,Math.PI*2);
    ctx.fillStyle=fill;ctx.fill();ctx.lineWidth=1.6;ctx.strokeStyle='#12161d';ctx.stroke();
}
function draw() {
    const w=view.clientWidth,h=view.clientHeight,dpr=devicePixelRatio;
    if(!w||!h) return;
    if(view.width!==Math.round(w*dpr)||view.height!==Math.round(h*dpr)){
        view.width=Math.round(w*dpr);view.height=Math.round(h*dpr);
    }
    ctx.setTransform(dpr,0,0,dpr,0,0);ctx.clearRect(0,0,w,h);
    const data=at(n),back=isOn('back'), combat=layout(clip).vertical;
    const unit=back?Math.min(w/640,h/360):Math.min(w/(combat?284:184),h/(combat?196:150));
    scale=unit*zoom*project.scales[room];sign=isOn('flip')?-1:1;
    ox=Math.round(w*(back?.5:combat?.5-.066*sign:.5+.045*sign)+pan[0]);
    oy=Math.round(h*(back?.80:.815)+pan[1]);
    if(back&&bg.complete&&bg.naturalWidth){
        ctx.drawImage(bg,ox-320*unit*zoom,oy-288*unit*zoom,640*unit*zoom,360*unit*zoom);
        ctx.fillStyle='#0d14212e';ctx.fillRect(0,0,w,h);
    } else {
        const step=Math.max(10,unit*zoom*8);
        for(let x=ox%step;x<w;x+=step) line([x,0],[x,h],'#98b2df11');
        for(let y=oy%step;y<h;y+=step) line([0,y],[w,y],'#98b2df11');
        ctx.setLineDash([4,6]);line([ox,0],[ox,h],'#a6b3ca45');ctx.setLineDash([]);
        ctx.fillStyle='#07091150';ctx.fillRect(0,oy,w,h-oy);
        ctx.fillStyle='#07081070';ctx.beginPath();ctx.ellipse(ox,oy,scale*23,scale*2.1,0,0,Math.PI*2);ctx.fill();
    }
    ctx.imageSmoothingEnabled=false;
    function sprite(frame,opacity) {
        ctx.save();ctx.translate(ox,oy);ctx.scale(sign*scale,scale);ctx.globalAlpha=opacity;
        ctx.drawImage(frame.canvas,-frame.fx,-frame.fy);ctx.restore();
    }
    if(isOn('onion')) {
        if(n>0) sprite(at(n-1),.22);
        if(n<count()-1) sprite(at(n+1),.22);
    }
    sprite(data,1);
    if(isOn('bounds')) {
        // Player.tscn body and PlayerController.attack_bounds(), normal gravity.
        const u=unit*zoom;
        ctx.save();ctx.translate(ox,oy);ctx.scale(sign*u,u);
        ctx.lineWidth=1.5/u;ctx.strokeStyle='#bde9ff';ctx.strokeRect(-11,-32,22,32);
        if(layout(clip)===sheets[1]){
            const extra={thrust:17,finisher:4,chain_5:7,charged:10}[clip]||0;
            const h=tuning.attack_height,y=tuning.attack_offset_y-16-h/2;
            ctx.strokeStyle='#ff9768';ctx.fillStyle='#ff885224';
            ctx.strokeRect(0,y,tuning.attack_reach+extra,h);
            if(n===15) ctx.fillRect(0,y,tuning.attack_reach+extra,h);
        }
        ctx.restore();
    }
    if(!back) line([0,oy+.5],[w,oy+.5],'#a3b6d050');
    if(data.overflow) {
        ctx.strokeStyle='#ff8877';ctx.strokeRect(...point([-data.fx,-data.fy]),data.w*scale*sign,data.h*scale);
    }
    const rig=data.rig, sel=$('bone').value;
    if(isOn('rig')) {
        const color=k=>k===sel?'#ffca75':k.startsWith('far')?'#83b9e6':'#78efdd';
        for(const p of ['arm','farArm','thigh','farThigh']) line(point(rig.torso[0]),point(rig[p][0]),'#7ddace70',1);
        for(const [key,[a,b]] of Object.entries(rig)) {
            line(point(a),point(b),'#121723ac',4);
            line(point(a),point(b),color(key),key===sel?3:1.65);
        }
        for(const [key,[,p]] of Object.entries(rig)) joint(p,color(key),key===sel?6:4);
        joint(rig.torso[0],'#fff2cc',6);
    }
    $('stamp').textContent='F'+pad(n)+'   /   '+data.w+' × '+data.h;
    $('diagnostic').textContent=data.overflow?'⚠  图集越界':combat&&n===15&&layout(clip)===sheets[1]?'✦  命中帧':back?rooms[room].label:'';
    $('diagnostic').classList.toggle('warn',data.overflow);
    $('zoomText').textContent=Math.round(zoom*100)+'%';
}
function zoomBy(factor) {zoom=clamp(zoom*factor,.35,4);draw();}
$('minus').onclick=()=>zoomBy(1/1.2);$('plus').onclick=()=>zoomBy(1.2);
$('zoomText').onclick=()=>{pan=[0,0];zoom=1;draw();};
view.onwheel=e=>{e.preventDefault();zoomBy(e.deltaY>0?1/1.1:1.1);};
for(const id of ['rig','onion','flip','back','bounds']) $(id).onclick=()=>{toggle(id);draw();};
let tool='';
function setTool(id) {
    tool=id;
    for(const t of ['brush','pick','erase']) $(t).classList.toggle('on',t===id);
    if(tool){setPlay(false);$('rig').classList.remove('on');}
    view.style.cursor=tool?'crosshair':'grab';
    draw();
}
for(const id of ['brush','pick','erase']) $(id).onclick=()=>setTool(tool===id?'':id);
$('clearPaint').onclick=()=>{if(opts().paint?.[n]) {begin();delete active().paint[n];changed();}};
view.oncontextmenu=e=>e.preventDefault();
function stroke(e) {
    const {w,h,fx,fy,pixels}=at(n);
    const x=Math.floor((e.offsetX-ox)*sign/scale)+fx,y=Math.floor((e.offsetY-oy)/scale)+fy;
    if(x<0||x>=w||y<0||y>=h) return;
    if(tool==='pick'){
        const k=(w*y+x)*4;
        if(pixels[k+3]) $('ink').value='#'+[...pixels.slice(k,k+3)].map(v=>v.toString(16).padStart(2,'0')).join('');
        return;
    }
    if(!drag.moved) {begin();drag.moved=true;}
    active().paint??={};
    const edits=active().paint[n]??={};
    const [a,b]=drag.last||[x,y],steps=Math.max(Math.abs(x-a),Math.abs(y-b),1);
    for(let i=1;i<=steps;i++) {
        const index=Math.round(a+(x-a)*i/steps)+w*Math.round(b+(y-b)*i/steps);
        if(drag.restore) delete edits[index];
        else edits[index]=tool==='erase'?-1:parseInt($('ink').value.slice(1),16);
    }
    drag.last=[x,y];cache.delete(n);changed(false);
}
view.onpointerdown=e=>{
    if(tool&&e.button!==1){
        setPlay(false);drag={paint:true,restore:e.button===2};
        view.setPointerCapture(e.pointerId);stroke(e);return;
    }
    const x=e.offsetX,y=e.offsetY,d=at(n);
    let key,dist=15;
    if(isOn('rig')&&e.button===0){
        const handles={...d.rig,root:[null,d.rig.torso[0]]};
        for(const [id,[,end]] of Object.entries(handles)){
            const [u,v]=point(end),r=Math.hypot(x-u,y-v);
            if(r<dist){dist=r;key=id;}
        }
    }
    if(key) {
        setPlay(false);tab(false);
        if(key!=='root') $('bone').value=key;
    }
    drag={key,x,y,pan,edit:d.edit,pivot:key&&key!=='root'?point(d.rig[key][0]):null};
    view.setPointerCapture(e.pointerId);sync();draw();
};
view.onpointermove=e=>{
    if(!drag) return;
    if(drag.paint){stroke(e);return;}
    const {key,x,y,edit,pivot}=drag, dx=e.offsetX-x,dy=e.offsetY-y;
    if(!key){pan=[drag.pan[0]+dx,drag.pan[1]+dy];draw();return;}
    if(!drag.moved) {
        if(Math.hypot(dx,dy)<2) return;
        begin();drag.moved=true;
    }
    if(key==='root') putKey({...edit,x:clamp(Math.round((edit.x||0)+dx/scale*sign),-64,64),
        y:clamp(Math.round((edit.y||0)+dy/scale),-64,64)});
    else {
        const angle=(u,v)=>Math.atan2(v-pivot[1],(u-pivot[0])*sign);
        const delta=angle(e.offsetX,e.offsetY)-angle(x,y);
        const value=Math.round((edit[key]||0)+delta/rad);
        putKey({...edit,[key]:((value+540)%360)-180});
    }
    cache.clear();changed(false);
};
view.onlostpointercapture=()=>{const moved=drag?.moved;drag=null;if(moved){timeline();sync();}};
document.onkeydown=e=>{
    if($('confirm').open || versions.open) return;
    const k=e.key.toLowerCase();
    if(e.ctrlKey&&k==='s') {e.preventDefault();if(!$('save').disabled) save();return;}
    if(['INPUT','SELECT'].includes(e.target.tagName)&&e.target.type!=='range') return;
    const actions=e.ctrlKey?{z:'undo',y:'redo'}:{' ':'play',arrowleft:'prev',arrowright:'next',b:'rig',o:'onion',k:'key'};
    if(Object.hasOwn(actions,k)){e.preventDefault();$(actions[k]).click();}
};
new ResizeObserver(draw).observe(view);
filter();choose(clip,n);scene();layers();requestAnimationFrame(tick);
