"""Placement-focused revisions; preserves all previous exports.
Native graphic composition with original illustrations and authentic UI pixels.
"""
from pathlib import Path
import hashlib,json,math,zipfile
from PIL import Image,ImageDraw,ImageFont,ImageFilter,ImageCms
ROOT=Path(__file__).resolve().parents[4]
OUT=ROOT/'marketing/app-store/creative-assets/refined/exports'
S=2; ORANGE='#FF7417'; CREAM='#FAF4EB'; INK='#1D201D'
PROFILE=ImageCms.ImageCmsProfile(ImageCms.createProfile('sRGB')).tobytes()
FONTS='/System/Library/Fonts/Supplemental/'
def txt(im,s,x,y,size,color=INK):
 ImageDraw.Draw(im).text((int(x*S),int(y*S)),s,font=ImageFont.truetype(FONTS+'Arial Black.ttf',int(size*S)),fill=color,anchor='lt')
def art(im,a,x,y,w,shadow=False):
 a=a.convert('RGBA'); a=a.resize((int(w*S),round(a.height*w*S/a.width)),Image.Resampling.LANCZOS)
 if shadow:
  sh=Image.new('RGBA',im.size);sh.paste((62,43,24,35),(int(x*S),int((y+14)*S)),a.getchannel('A'))
  im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(16*S)))
 im.alpha_composite(a,(int(x*S),int(y*S)))
def trail(im,h):
 d=ImageDraw.Draw(im)
 for offset in [0,100,200]:
  pts=[(x*S,int((h-80+offset-0.12*x-80*math.sin(x/450))*S)) for x in range(-100,2021,4)]
  d.line(pts,fill='#FF9B50',width=3*S)
runner=Image.open(ROOT/'summit/Assets.xcassets/Mascot/MascotRunning.imageset/MascotRunning.png')
raw=Image.open(ROOT/'marketing/app-store/captures/02-session.png').convert('RGBA')
card=raw.crop((42,990,1278,2446));mask=Image.new('L',card.size)
ImageDraw.Draw(mask).rounded_rectangle((0,0,card.width-1,card.height-1),radius=80,fill=255);card.putalpha(mask)
records=[]
# Header: only a short headline and illustration; central artwork, empty top corners.
im=Image.new('RGBA',(3840,1646),ORANGE);trail(im,823)
txt(im,'One set',400,282,124,CREAM);txt(im,'closer.',400,425,124,CREAM)
art(im,runner,1000,125,600)
# Mountain foothold: decorative paths only, no quantitative claims.
name='summit-refined-header'; im.convert('RGB').save(OUT/(name+'.png'),icc_profile=PROFILE)
# Search: direct workout message and a larger authentic exercise card.
srch=Image.new('RGBA',(3840,2560),CREAM)
txt(srch,'Log',130,185,148,ORANGE);txt(srch,'your',130,353,148,ORANGE);txt(srch,'lifts.',130,521,148,ORANGE)
art(srch,card,790,80,990,True)
art(srch,runner,75,765,570)
srch.convert('RGB').save(OUT/'summit-refined-search-results.png',icc_profile=PROFILE)
for name in ['summit-refined-header','summit-refined-search-results']:
 p=OUT/(name+'.png');im=Image.open(p);assert im.mode=='RGB' and im.info.get('icc_profile')
 preview=im.copy();preview.thumbnail((1440,960));preview.save(OUT/(name+'-preview.jpg'),quality=95,icc_profile=PROFILE)
 records.append(dict(file=p.name,width=im.width,height=im.height,mode=im.mode,sha256=hashlib.sha256(p.read_bytes()).hexdigest()))
(OUT/'manifest.json').write_text(json.dumps(records,indent=2)+'\n')
# Local scale/crop study based on the observed Firefox preview. It is not an Apple preview.
# Header approximately loses its outer 150 design pixels; top nav covers corner regions.
header=Image.open(OUT/'summit-refined-header.png')
header=header.crop((300,0,3540,1646)).resize((390,198),Image.Resampling.LANCZOS)
search=Image.open(OUT/'summit-refined-search-results.png').resize((358,239),Image.Resampling.LANCZOS)
sheet=Image.new('RGB',(900,690),'#E9E6DF');d=ImageDraw.Draw(sheet)
f=ImageFont.truetype(FONTS+'Arial Bold.ttf',20)
d.text((35,25),'LOCAL SCALE STUDY — approximate, not Apple Preview',font=f,fill=INK)
d.rounded_rectangle((30,80,440,620),radius=35,fill='white')
sheet.paste(header,(40,95));d=ImageDraw.Draw(sheet)
for x in [60,386]:
 d.ellipse((x,130,x+32,162),fill='#FFFDF8',outline='#DED5C8')
d.text((70,133),'‹',font=f,fill=INK);d.text((396,136),'↑',font=f,fill=INK)
d.text((55,320),'Summit: Workout Tracker',font=f,fill=INK)
d.text((55,355),'Header / narrow crop + navigation',font=ImageFont.truetype(FONTS+'Arial.ttf',16),fill='#62645D')
d.rounded_rectangle((470,80,880,620),radius=35,fill='white')
d.text((495,125),'Summit: Workout Tracker',font=f,fill=INK)
sheet.paste(search,(496,195));d=ImageDraw.Draw(sheet)
d.text((496,455),'Search / shown at phone width',font=ImageFont.truetype(FONTS+'Arial.ttf',16),fill='#62645D')
sheet.save(OUT/'phone-scale-review.jpg',quality=95,icc_profile=PROFILE)
with zipfile.ZipFile(OUT.parent/'Summit-Refined-Header-and-Search.zip','w',zipfile.ZIP_DEFLATED) as z:
 for r in records:z.write(OUT/r['file'],r['file'])
print(json.dumps(records,indent=2))
