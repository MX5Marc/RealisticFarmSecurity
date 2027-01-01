"""Blender aud transcode of the supplied drilling sample, without musical material."""
from pathlib import Path
import aud,wave
base=Path(__file__).resolve().parents[1]
src=base/'art/drill_install.wav'
dest=base/'FS25_DM_RealisticFarmSecurity/sounds/drill_install.ogg'
with wave.open(str(src)) as w:
    assert w.getparams()[:4]==(1,2,44100,185220)
aud.Sound(str(src)).write(str(dest),44100,1,aud.FORMAT_S16,aud.CONTAINER_OGG,aud.CODEC_VORBIS,128000,1024)
decoded=aud.Sound(str(dest)).data()
print('Decoded mono OGG',decoded.shape,'peak',float(abs(decoded).max()))
assert decoded.shape[1]==1 and abs(len(decoded)-185220)<900 and .1<float(abs(decoded).max())<1
