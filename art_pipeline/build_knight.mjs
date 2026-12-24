import { writeFileSync, readFileSync, existsSync } from 'node:fs';
import { deflateSync, crc32 } from 'node:zlib';
import { resolve, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { sheets, render, arsenal } from './knight_pixels.mjs';
import { ballroomClips } from './knight_ballroom.mjs';

// PNG writer, RGBA with no filtering, one independently addressable row per clip.
function chunk(name, bytes) {
    const data=Buffer.concat([Buffer.from(name),bytes]);
    const header=Buffer.alloc(4), crc=Buffer.alloc(4);
    header.writeUInt32BE(bytes.length);
    crc.writeUInt32BE(crc32(data));
    return Buffer.concat([header,data,crc]);
}

// Build in memory. Any out-of-cell pixels abort before a file is written.
export function compile(project={},subset=sheets) {
    // 敌人和编辑器保留原剑。玩家另用空手图集，两者共用完全相同的采样时刻。
    const base=subset.filter(s=>s!==arsenal);
    const held=subset.includes(arsenal)||subset.includes(sheets[1])?[...base,arsenal]:base;
    return {...atlas(project,base,false),...atlas(project,base,true),
        ...atlas(project,held,false,true),...atlas(project,held,true,true)};
}

// Preserve all original cell indices, including the contact and grip tracks.
// Only continuous cycles advance across the last half of the final cell.
const cycles=new Set(['idle','run','stairs','wall','climb','swing']);
function atlas(project,subset,half,freeHand=false) {
    const files={}, gloves=[];
    for(const {name,rows,w,h,count,vertical} of subset) {
        const width=(vertical?rows.length:count)*w, height=(vertical?count:rows.length)*h;
        const ihdr=Buffer.alloc(13), pitch=width*4+1;
        ihdr.writeUInt32BE(width); ihdr.writeUInt32BE(height,4);
        ihdr[8]=8; ihdr[9]=6;
        const rgba=Buffer.alloc(pitch*height);
        const grips=[];
        rows.forEach((clip,row)=>{
            const track=[];
            for(let n=0;n<count;n++) {
                const advance=half && (n<count-1 || cycles.has(clip)) && !(clip==='brake' && n%4===3);
                const time=advance?n+0.5:n;
                const {pixels,overflow,sockets,weapon}=render(clip,time,project,freeHand);
                if(overflow) throw Error(clip+' · F'+time+' 超出图集边界，请调整姿势或素材。');
                track.push(freeHand?weapon:sockets.farHand[0].map(Math.round));
                const base=(vertical?n:row)*h*pitch+1+(vertical?row:n)*w*4;
                for(let y=0;y<h;y++) rgba.set(pixels.subarray(y*w*4,(y+1)*w*4),base+y*pitch);
            }
            if(freeHand) grips.push(track);
            else if(!half && ballroomClips.includes(clip)) gloves.push('  "'+clip+'": '+JSON.stringify(track));
        });
        const basename=name+(freeHand?'_held':'')+(half?'_half':'');
        if(freeHand) files[basename+'.json']=Buffer.from(JSON.stringify(grips)+'\n');
        files[basename+'.png']=Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),
            chunk('IHDR',ihdr),chunk('IDAT',deflateSync(rgba,{level:9})),chunk('IEND',Buffer.alloc(0))]);
    }
    if(gloves.length) files['knight_gloves.json']=Buffer.from('{\n'+gloves.join(',\n')+'\n}\n');
    return files;
}

if(resolve(process.argv[1]||'')===fileURLToPath(import.meta.url)) {
    const projectPath='art_pipeline/pcg/applied.json';
    const project=existsSync(projectPath)?JSON.parse(readFileSync(projectPath,'utf8')):{};
    for(const [name,data] of Object.entries(compile(project)))
        writeFileSync(join('assets/descent/player',name),data);
}
