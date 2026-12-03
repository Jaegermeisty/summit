"""Compose Summit's existing artwork and authentic UI into App Store creatives.
No generated interface, changed app assets, or runtime fixture data.
"""
from pathlib import Path
import math, json, hashlib
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageCms

ROOT = Path(__file__).resolve().parents[4]
OUT = ROOT / 'marketing/app-store/creative-assets/exports'
S = 2
ORANGE = '#FF7417'
CREAM = '#FAF4EB'
INK = '#1D201D'
FONT = '/System/Library/Fonts/Supplemental/'
profile = ImageCms.ImageCmsProfile(ImageCms.createProfile('sRGB')).tobytes()

def text(im, value, pos, size, face='Arial Black.ttf', fill=CREAM):
    ImageDraw.Draw(im).text(tuple(round(a*S) for a in pos),value,font=ImageFont.truetype(FONT+face,round(size*S)),fill=fill,anchor='lt',stroke_width=0)

def contours(im, h):
    d=ImageDraw.Draw(im)
    for offset in [0,120,240]:
        points=[]
        for x in range(-50,2001,5):
            y= h*.80 + offset - 130*math.sin((x+400)/700) - .21*x
            points.append((x*S,y*S))
        d.line(points,fill='#FF9B50',width=3*S)

def paste(im, art, xy, width, angle=0, shadow=False):
    art=art.convert('RGBA')
    art=art.resize((round(width*S),round(art.height*width*S/art.width)),Image.Resampling.LANCZOS)
    if angle: art=art.rotate(angle,Image.Resampling.BICUBIC,expand=True)
    x,y=(round(v*S) for v in xy)
    if shadow:
        sh=Image.new('RGBA',im.size)
        sh.paste((90,38,8,55),(x,y+20*S),art.getchannel('A'))
        sh=sh.filter(ImageFilter.GaussianBlur(22*S))
        im.alpha_composite(sh)
    im.alpha_composite(art,(x,y))

raw=Image.open(ROOT/'marketing/app-store/captures/02-session.png').convert('RGBA')
# Unaltered pixels of the full Bench Press card, including targets, weight and sets.
card=raw.crop((42,990,1278,2446))
mask=Image.new('L',card.size)
ImageDraw.Draw(mask).rounded_rectangle((0,0,card.width-1,card.height-1),radius=80,fill=255)
card.putalpha(mask)
mascot=Image.open(ROOT/'summit/Assets.xcassets/Mascot/MascotRunning.imageset/MascotRunning.png')
records=[]
for name, h in [('summit-header',823),('summit-search-results',1280)]:
    im=Image.new('RGBA',(1920*S,h*S),ORANGE)
    contours(im,h)
    if h==823:
        text(im,'Summit',(154,112),74,'Arial Bold Italic.ttf')
        text(im,'WORKOUT TRACKER',(158,206),22,'Arial Bold.ttf',INK)
        text(im,'Lift. Log.',(148,296),124)
        text(im,'Go again.',(148,435),124)
        paste(im,card,(1140,40),590,angle=6,shadow=True)
        paste(im,mascot,(750,328),535)
    else:
        text(im,'Summit',(154,154),88,'Arial Bold Italic.ttf')
        text(im,'WORKOUT TRACKER',(159,262),25,'Arial Bold.ttf',INK)
        text(im,'Lift. Log.',(148,366),146)
        text(im,'Go again.',(148,530),146)
        paste(im,card,(1080,290),680,angle=6,shadow=True)
        paste(im,mascot,(395,670),690)
    path=OUT/(name+'.png')
    im.convert('RGB').save(path,icc_profile=profile)
    preview=im.convert('RGB'); preview.thumbnail((1440,960))
    preview.save(OUT/(name+'-preview.jpg'),quality=94,icc_profile=profile)
    records.append(dict(file=path.name,width=im.width,height=im.height,mode='RGB',sha256=hashlib.sha256(path.read_bytes()).hexdigest()))
(OUT/'manifest.json').write_text(json.dumps(records,indent=2)+'\n')
print(json.dumps(records,indent=2))
