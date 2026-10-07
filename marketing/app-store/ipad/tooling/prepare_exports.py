"""Validate and package the six native Figma iPad exports without altering UI pixels."""
import hashlib
import io
import json
import pathlib
import sys
import zipfile
from PIL import Image, ImageCms

source, output = map(pathlib.Path, sys.argv[1:3])
output.mkdir(parents=True, exist_ok=True)
names = ['01-lift-log-go-again', '02-one-set-closer', '03-progress-with-receipts',
         '04-push-pull-legs-repeat', '05-a-stronger-bench', '06-look-back-lift-forward']
profile = ImageCms.ImageCmsProfile(ImageCms.createProfile('sRGB')).tobytes()
manifest, previews, seen = [], [], set()
with zipfile.ZipFile(source) as archive:
    for filename in sorted(archive.namelist()):
        if not filename.endswith('.png'):
            continue
        number = int(filename.split('/')[0].split()[1])
        assert 1 <= number <= 6 and number not in seen, filename
        seen.add(number)
        image = Image.open(io.BytesIO(archive.read(filename)))
        image.load()
        assert image.size == (2064, 2752), (filename, image.size)
        if 'A' in image.getbands():
            assert image.getchannel('A').getextrema() == (255, 255), filename
        path = output / (names[number - 1] + '.png')
        image.convert('RGB').save(path, icc_profile=profile)
        manifest.append(dict(file=path.name, figmaSource=filename, width=2064,
                             height=2752, mode='RGB', profile='sRGB',
                             sha256=hashlib.sha256(path.read_bytes()).hexdigest()))
        preview = image.convert('RGB')
        preview.thumbnail((516, 688))
        previews.append((number, preview))
assert seen == set(range(1, 7)), seen
sheet = Image.new('RGB', (1548, 1376), '#FAF4EB')
for number, image in previews:
    sheet.paste(image, (((number - 1) % 3) * 516, ((number - 1) // 3) * 688))
sheet.save(output / 'contact-sheet.png', icc_profile=profile)
(output / 'export-manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
with zipfile.ZipFile(output.parent / 'Summit-iPad-App-Store.zip', 'w',
                     compression=zipfile.ZIP_DEFLATED) as archive:
    for record in manifest:
        archive.write(output / record['file'], record['file'])
print('Validated and packaged six 2064 × 2752 opaque sRGB native exports.')
