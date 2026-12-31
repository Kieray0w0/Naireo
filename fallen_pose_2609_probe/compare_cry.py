from pathlib import Path
from bisect import bisect_right
from itertools import accumulate
from PIL import Image, ImageDraw, ImageFont
import numpy as np

root = Path(__file__).resolve().parent
ref = Image.open(root.parent/'CheeseRun/naishuku.GIF')
font = ImageFont.truetype('C:/Windows/Fonts/msyh.ttc', 18)
frames, delays = [], []
for i in range(ref.n_frames):
    ref.seek(i)
    frames.append(ref.convert('RGB'))
    delays.append(ref.info.get('duration') or 80)
ends = list(accumulate(delays))

def load(group, name):
    with Image.open(root/group/(name+'.png')) as image:
        return image.convert('RGB')

def strip(images, labels, width):
    sheet = Image.new('RGB', (width*len(images), width+36), '#24252b')
    pen = ImageDraw.Draw(sheet)
    for i, (image, label) in enumerate(zip(images, labels)):
        sheet.paste(image.resize((width,width), Image.Resampling.LANCZOS), (i*width,36))
        pen.text((i*width+10,4), label, font=font, fill='white')
    return sheet

labels = ['原 GIF', '修改前 · 同相位关键帧', '修改后 · Godot 实机']
old = [load('before',f'cry-{i:02}') for i in range(12)]
new = [load('final',f'motion-{i:02}') for i in range(58)]
# Use exact centisecond delays, including the 130 ms reference holds.
timeline = sorted(set(range(0,ends[-1],20)) | set(ends) | {0})
sequence = []
for t in timeline[:-1]:
    i = bisect_right(ends,t)
    sequence.append(strip([frames[i],old[i],new[t//20]],labels,276))
sequence[0].save(root/'cry-comparison.gif',save_all=True,append_images=sequence[1:],duration=np.diff(timeline).tolist(),loop=0,disposal=1)
strip([frames[4],old[4],load('final','cry-04')],labels,344).save(root/'cry-peak.png')
strip([old[11],load('before','no-face'),load('before','no-cast'),load('final','standard-diffuse'),load('final','cry-11')],['原版','原版 · 隐藏眼口与高光','原版 · 关闭奶鼠投影','新版 · 默认漫反射','新版 · 环绕漫反射'],260).save(root/'body-comparison.png')
with Image.open(root/'cry-comparison.gif') as im:
    duration = 0
    for j in range(im.n_frames):
        im.seek(j)
        duration += im.info['duration']
    assert duration == ends[-1]
    print(im.size,im.n_frames,duration)
