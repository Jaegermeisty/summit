"""Validate a six-frame native Figma PNG export ZIP and prepare App Store files."""
import hashlib
import io
import json
import pathlib
import sys
import zipfile
from PIL import Image, ImageCms

source = pathlib.Path(sys.argv[1])
output = pathlib.Path(sys.argv[2])
output.mkdir(parents=True, exist_ok=True)
names = {1: '01-your-training', 2: '02-every-set', 3: '03-visible-progress',
         4: '04-your-routine', 5: '05-your-lifts', 6: '06-your-history'}
profile = ImageCms.ImageCmsProfile(ImageCms.createProfile('sRGB')).tobytes()
manifest, previews, seen = [], [], set()
with zipfile.ZipFile(source) as archive:
    for filename in sorted(archive.namelist()):
        if not filename.lower().endswith('.png'):
            continue
        number = int(filename[:2])
        assert number in names and number not in seen, filename
        seen.add(number)
        image = Image.open(io.BytesIO(archive.read(filename)))
        image.load()
        assert image.size == (1320, 2868), (filename, image.size)
        if 'A' in image.getbands():
            assert image.getchannel('A').getextrema() == (255, 255), filename
        # Remove the redundant opaque alpha channel; app pixels remain unchanged.
        path = output / (names[number] + '.png')
        image.convert('RGB').save(path, icc_profile=profile)
        manifest.append(dict(file=path.name, figmaSource=filename, width=1320,
                             height=2868, mode='RGB', profile='sRGB',
                             sha256=hashlib.sha256(path.read_bytes()).hexdigest()))
        preview = image.convert('RGB')
        preview.thumbnail((440, 956))
        previews.append((number, preview))
assert seen == set(names), seen
sheet = Image.new('RGB', (1320, 1912), '#FAF4EB')
for number, image in previews:
    sheet.paste(image, (((number - 1) % 3) * 440, ((number - 1) // 3) * 956))
sheet.save(output / 'contact-sheet.png', icc_profile=profile)
(output / 'export-manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
print('Validated six 1320 × 2868 opaque sRGB exports.')
