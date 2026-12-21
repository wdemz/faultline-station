// Original 32 kHz mono cues for the cloud sea. Run with node from project root.
import { writeFileSync } from 'node:fs'
const rate = 32000
const tau = Math.PI * 2
const {sin, pow, exp} = Math
function render(name, seconds, voice, echoes) {
  const count = Math.round(rate * seconds)
  const wave = new Float64Array(count)
  for (let i = 0; i < count; ++i) wave[i] = voice(i/rate)
  const data = Buffer.alloc(44 + 2*count)
  data.write('RIFF', 0)
  data.writeUInt32LE(data.length - 8, 4)
  data.write('WAVEfmt ', 8)
  data.writeUInt32LE(16, 16)
  data.writeUInt16LE(1, 20)
  data.writeUInt16LE(1, 22)
  data.writeUInt32LE(rate, 24)
  data.writeUInt32LE(rate*2, 28)
  data.writeUInt16LE(2, 32)
  data.writeUInt16LE(16, 34)
  data.write('data', 36)
  data.writeUInt32LE(count * 2, 40)
  let peak = 0
  for (let i=0; i<count; i++) {
    let s = wave[i]
    for (const [offset, gain] of echoes) s += (wave[i-offset] || 0)*gain
    s *= Math.min(1, (count-i-1)/(rate*.045))
    if (!Number.isFinite(s) || Math.abs(s)>1) throw Error(name+' invalid sample '+i)
    peak = Math.max(peak, Math.abs(s))
    data.writeInt16LE(Math.round(s*32767),44+i*2)
  }
  writeFileSync('assets/sky_belfry/'+name+'.wav',data)
  console.log(name,seconds,'s, peak',peak.toFixed(3))
}
let phase=0
render('cloud_song',4.35, t=>{
  if (t<=.32 || t>=3.45) return 0
  const u = (t-.32)/3.13
  const hz = 146.83*(1+.50*pow(sin(Math.PI*u),2)+.009*sin(13*t)) + 5*sin(t*3)
  phase += tau*hz/rate
  const breath = pow(sin(Math.PI*u),1.35)*(.84+.16*sin(t*5))
  return breath*(.41*sin(phase)+.16*sin(2*phase+.4*sin(t*9))+.05*sin(3*phase)+.07*sin(phase*.5))
},[[5329,.22],[7682,.15],[15241,.14],[18622,.07],[24978,.045]])
render('cloud_step',.39, t=>{
  const p = tau*(330*t+560*t*t)
  return (1-exp(-t*160))*exp(-t*15)*(.57*sin(p)+.26*sin(p*2.01)+.085*sin(p*3.1))
},[[1905,.19],[4030,.08]])
