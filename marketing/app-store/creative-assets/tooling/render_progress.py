"""Second, separate Summit creative: Look how far you've come.
Composes existing illustration and real app UI; preserves the first concept.
"""
from pathlib import Path
import math, json, hashlib, zipfile
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageCms
ROOT=Path(__file__).resolve().parents[4]
OUT=ROOT/'marketing/app-store/creative-assets/progress/exports'
S=2
MINT='#E6F3EE'; INK='#1D201D'; ORANGE='#FF7417'; CREAM='#FAF4EB'
FONTS='/System/Library/Fonts/Supplemental/'
PROFILE=ImageCms.ImageCmsProfile(ImageCms.createProfile('sRGB')).tobytes()
def txt(im,value,x,y,size,face='Arial Black.ttf',color=INK):
 ImageDraw.Draw(im).text((round(x*S),round(y*S)),value,font=ImageFont.truetype(FONTS+face,round(size*S)),fill=color,anchor='lt')
def art(im,source,x,y,w,shadow=False):
 a=source.convert('RGBA'); a=a.resize((round(w*S),round(a.height*w*S/a.width)),Image.Resampling.LANCZOS)
 if shadow:
  sh=Image.new('RGBA',im.size); sh.paste((29,65,48,35),(round(x*S),round((y+14)*S)),a.getchannel('A'))
  im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(18*S)))
 im.alpha_composite(a,(round(x*S),round(y*S)))
def trail(im,h):
 d=ImageDraw.Draw(im)
 # A decorative climbing trail, not an additional data series.
 if h==823:
  pts=[(-100,880),(810,880),(1110,666),(1235,706),(1420,526),(1540,562),(1700,492),(2020,492)]
 else:
  pts=[(-100,1340),(720,1340),(1070,1030),(1190,1080),(1420,905),(1540,945),(1700,852),(2020,852)]
 p=[(round(x*S),round(y*S)) for x,y in pts]
 d.polygon(p+[(2020*S,h*S),(-100*S,h*S)],fill='#FBE3C4')
 d.line(p,fill=ORANGE,width=13*S,joint='curve')
 for x,y in p[2:-1]:d.ellipse((x-6*S,y-6*S,x+6*S,y+6*S),fill=ORANGE)
 # Faint repeated contours echo the current campaign's mountain paths.
 for shift in [68,136]:
  d.line([(x,y+shift*S) for x,y in p],fill='#EACDB0',width=2*S,joint='curve')
raw=Image.open(ROOT/'marketing/app-store/captures/03-overview.png').convert('RGBA')
card=raw.crop((48,818,1272,1424))
mask=Image.new('L',card.size)
ImageDraw.Draw(mask).rounded_rectangle((0,0,card.width-1,card.height-1),radius=72,fill=255)
card.putalpha(mask)
mascot=Image.open(ROOT/'summit/Assets.xcassets/Mascot/MascotWinning.imageset/MascotWinning.png')
records=[]
for name,h in [('summit-progress-header',823),('summit-progress-search-results',1280)]:
 im=Image.new('RGBA',(1920*S,h*S),MINT)
 trail(im,h)
 if h==823:
  txt(im,'Summit',154,90,72,'Arial Bold Italic.ttf',ORANGE)
  txt(im,'WORKOUT TRACKER',158,178,20,'Arial Bold.ttf')
  txt(im,'Look how far',148,240,102)
  txt(im,"you’ve come.",148,353,102)
  art(im,card,158,480,600,True)
  txt(im,'Analytics with Summit Pro · In-app purchase',164,792,15,'Arial.ttf','#62645D')
  art(im,mascot,1080,60,690)
 else:
  txt(im,'Summit',154,128,88,'Arial Bold Italic.ttf',ORANGE)
  txt(im,'WORKOUT TRACKER',159,237,25,'Arial Bold.ttf')
  txt(im,'Look how far',148,348,138)
  txt(im,"you’ve come.",148,500,138)
  art(im,card,158,795,870,True)
  txt(im,'Analytics with Summit Pro · In-app purchase',166,1240,18,'Arial.ttf','#62645D')
  art(im,mascot,1100,430,700)
 path=OUT/(name+'.png'); im.convert('RGB').save(path,icc_profile=PROFILE)
 preview=im.convert('RGB');preview.thumbnail((1440,960));preview.save(OUT/(name+'-preview.jpg'),quality=94,icc_profile=PROFILE)
 records.append(dict(file=path.name,width=im.width,height=im.height,mode='RGB',sha256=hashlib.sha256(path.read_bytes()).hexdigest()))
(OUT/'manifest.json').write_text(json.dumps(records,indent=2)+'\n')
with zipfile.ZipFile(OUT.parent/'Summit-Progress-Header-and-Search.zip','w',zipfile.ZIP_DEFLATED) as z:
 for r in records:z.write(OUT/r['file'],r['file'])
print(json.dumps(records,indent=2))
