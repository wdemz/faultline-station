import { createServer } from 'node:http';
import { readFileSync, existsSync, renameSync, writeFileSync, mkdirSync, copyFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { execFile } from 'node:child_process';
import { compile } from '../build_knight.mjs';
import { layout, sheets } from '../knight_pixels.mjs';
import { slots, bones } from './rig.mjs';

const dir=fileURLToPath(new URL('./',import.meta.url));
const root=resolve(dir,'../..');
const draft=join(dir,'draft.json'), applied=join(dir,'applied.json');
const snapshots=new Map(['/initial','/revision'].map(route=>[route,join(dir,route.slice(1)+'.json')]));
const config=join(root,'config/character_scales.json');
const player=join(root,'assets/descent/player');
const read=p=>JSON.parse(readFileSync(p,'utf8'));
const rooms=read(config);
const fallback={version:1,clips:{},layers:[],scales:{}};
const resources=new Map();
for(const name of ['index.html','studio.css','studio.mjs','rig.mjs'])
    resources.set('/pcg/'+name,join(dir,name));
for(const name of ['knight_pixels','knight_motion','knight_run','knight_ballroom','knight_attacks','weapon_moves'])
    resources.set('/'+name+'.mjs',resolve(dir,'../'+name+'.mjs'));
for(const {bg} of Object.values(rooms)) {
    if(!/^[A-Za-z0-9]+$/.test(bg)) continue;
    resources.set('/bg/'+bg+'.png',join(root,'assets/descent',/^[a-z]+$/.test(bg)?'vistas':'rooms',bg+'.png'));
}
function check(ok) {if(!ok) throw Error('无效的工程参数，请检查素材、关键帧和场景倍率。');}
const inRange=(v,min,max)=>Number.isFinite(v)&&v>=min&&v<=max;
export function validate(p) {
    check(p.version===1 && Array.isArray(p.layers) && p.layers.length<=64);
    for(const [id,value] of Object.entries(p.scales))
        check(Object.hasOwn(rooms,id)&&inRange(value,.5,2));
    for(const [id,c] of Object.entries(p.clips)) {
        const s=layout(id);
        check(s && ['single','smooth','hold'].includes(c.mode||'smooth'));
        for(const [n,dots] of Object.entries(c.paint||{})) {
            check(Number.isInteger(+n)&&inRange(+n,0,s.count-1));
            for(const [i,value] of Object.entries(dots))
                check(Number.isInteger(+i)&&inRange(+i,0,s.w*s.h-1)&&Number.isInteger(value)&&inRange(value,-1,0xffffff));
        }
        for(const [n,pose] of Object.entries(c.keys||{})) {
            check(Number.isInteger(+n)&&inRange(+n,0,s.count-1));
            for(const [name,value] of Object.entries(pose))
                check((Object.hasOwn(bones,name)||['x','y'].includes(name))&&inRange(value,-180,180));
        }
    }
    for(const l of p.layers) {
        check(Object.hasOwn(slots,l.slot) && typeof l.name==='string' && (!l.clip||layout(l.clip)));
        check(l.frame==null||(l.clip&&Number.isInteger(l.frame)&&inRange(l.frame,0,layout(l.clip).count-1)));
        check([l.w,l.h].every(v=>Number.isInteger(v)&&inRange(v,1,512)));
        check([l.rotation,l.x,l.y].every(v=>inRange(v,-180,180)) && inRange(l.scale,.01,6));
        check(Math.max(l.w,l.h)*l.scale<=512 && typeof l.rgba==='string' && atob(l.rgba).length===4*l.w*l.h);
    }
}
function atomic(path,data) {
    writeFileSync(path+'.tmp',data);
    renameSync(path+'.tmp',path);
}
function publish(p) {
    const previous=existsSync(applied)?read(applied):fallback;
    const affected=sheets.filter(({rows})=>{
        const settings=state=>JSON.stringify([rows.map(id=>state.clips[id]),
            state.layers.filter(layer=>!layer.clip||rows.includes(layer.clip))]);
        return settings(previous)!==settings(p);
    });
    const updates=new Map();
    if(affected.length) {
        const next=compile(p,affected), before=compile(previous,affected);
        for(const [name,data] of Object.entries(next)) {
            if(data.equals(before[name])) continue;
            const path=join(player,name);
            if(!readFileSync(path).equals(before[name])) throw Error(name+' 已被外部修改，已停止写入。请先核对原图。');
            updates.set(path,data);
        }
    }
    const current=read(config);
    for(const [key,room] of Object.entries(current)) room.scale=p.scales[key]??room.scale;
    const json='{\n'+Object.entries(current).map(([id,r])=>'  '+JSON.stringify(id)+': '+JSON.stringify(r)).join(',\n')+'\n}\n';
    if(json!==readFileSync(config,'utf8').replaceAll('\r','')) updates.set(config,json);
    updates.set(applied,JSON.stringify(p));
    const backup=join(dir,'backup');
    mkdirSync(backup,{recursive:true});
    for(const path of updates.keys()) {
        const dest=join(backup,path.split(/[\\/]/).pop());
        if(existsSync(path)&&!existsSync(dest)) copyFileSync(path,dest);
    }
    const written=[];
    try {
        for(const [path,data] of updates) {
            const old=existsSync(path)?readFileSync(path):null;
            atomic(path,data);
            written.push([path,old]);
        }
    } catch(error) {
        for(const [path,old] of written) if(old) atomic(path,old);
        throw error;
    }
}
const port=Number(process.env.KNIGHT_PCG_PORT||17861);
const host='127.0.0.1:'+port, origin='http://'+host, url=origin+'/pcg/index.html';
const server=createServer(async(req,res)=>{
    res.setHeader('Cache-Control','no-store');
    res.setHeader('Content-Security-Policy',"default-src 'self'; img-src 'self' blob: data:; style-src 'self' 'unsafe-inline'; frame-ancestors 'none'");
    const send=(status,data)=>{res.writeHead(status,{'Content-Type':'application/json; charset=utf-8'});res.end(JSON.stringify(data));};
    try {
        if(req.headers.host!==host) return send(403,{});
        const snapshot=snapshots.get(req.url);
        if(req.method==='GET') {
            if(snapshot) {
                if(!existsSync(snapshot)) return send(404,{error:'尚未保存这个版本。'});
                const project=read(snapshot);
                validate(project);
                for(const [id,r] of Object.entries(rooms)) project.scales[id]??=r.scale;
                return send(200,{project});
            }
            if(req.url==='/') {res.writeHead(302,{Location:'/pcg/index.html'});return res.end();}
            if(req.url==='/project') {
                const catalog=read(config), hasDraft=existsSync(draft);
                const p=hasDraft?read(draft):existsSync(applied)?read(applied):structuredClone(fallback);
                for(const [key,r] of Object.entries(catalog)) if(!hasDraft||p.scales[key]==null) p.scales[key]=r.scale;
                const {tuning}=read(join(root,'config/descent_professions.json')).professions.knight;
                return send(200,{project:p,rooms:catalog,hasDraft,tuning});
            }
            const path=resources.get(req.url);
            if(path) {
                const mime={html:'text/html',css:'text/css',mjs:'text/javascript',png:'image/png'};
                const bytes=readFileSync(path);
                res.writeHead(200,{'Content-Type':mime[path.split('.').pop()]});
                return res.end(bytes);
            }
        }
        if(req.method==='POST' && (snapshot||['/draft','/apply'].includes(req.url))) {
            if(req.headers.origin!==origin||req.headers['content-type']!=='application/json') return send(403,{});
            const chunks=[];
            let size=0;
            for await(const chunk of req) {
                size+=chunk.length;
                if(size>24*1024*1024) throw Error('工程超过 24 MB，请减少素材。');
                chunks.push(chunk);
            }
            const p=JSON.parse(Buffer.concat(chunks));
            validate(p);
            if(snapshot && existsSync(snapshot) && req.headers['if-none-match']==='*')
                return send(409,{error:'该版本已存在。'});
            atomic(snapshot||draft,JSON.stringify(p));
            if(req.url==='/apply') publish(p);
            return send(200,{ok:true});
        }
        send(404,{});
    } catch(e) {send(400,{error:e.message});}
});
function open() {
    console.log('骑士动作工坊  '+url+'   Ctrl+C 关闭服务');
    if(process.argv.includes('--open')) execFile('rundll32.exe',['url.dll,FileProtocolHandler',url],{windowsHide:true});
}
if(resolve(process.argv[1]||'')===fileURLToPath(import.meta.url)) {
    server.on('error',async e=>{
        if(e.code==='EADDRINUSE') {
            try {if((await (await fetch(origin+'/project')).json()).project.version===1) return open();} catch {}
        }
        console.error(e.message); process.exitCode=1;
    });
    server.listen(port,'127.0.0.1',open);
}
