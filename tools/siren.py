"""Build a short repeating synthetic alarm sweep in Blender's audio encoder."""
from math import cos, sin, pi
from pathlib import Path
import aud, array, wave
base=Path(__file__).resolve().parents[1]
waveform=base/'build/siren.wav'
out=base/'FS25_DM_RealisticFarmSecurity/sounds/siren.ogg'
rate=44100
phase=0
samples=array.array('h')
for i in range(rate):
    t=i/rate
    phase+=2*pi*(925-275*cos(4*pi*t))/rate
    envelope=min(1,t*100,(1-t)*100)
    samples.append(int(12500*envelope*(sin(phase)+.13*sin(phase*3))))
with wave.open(str(waveform),'wb') as w:
    w.setparams((1,2,rate,0,'NONE',''))
    w.writeframes(samples.tobytes())
aud.Sound(str(waveform)).write(str(out),rate,1,aud.FORMAT_S16,aud.CONTAINER_OGG,aud.CODEC_VORBIS,96000,1024)
decoded=aud.Sound(str(out)).data()
assert decoded.shape[1]==1 and abs(len(decoded)-rate)<900 and .1<float(abs(decoded).max())<1
