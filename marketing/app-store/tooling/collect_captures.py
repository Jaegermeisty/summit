"""Collect named XCUITest app captures; retain the attachment manifest as provenance."""
import json, pathlib, shutil, sys
source, output = map(pathlib.Path, sys.argv[1:3])
output.mkdir(parents=True, exist_ok=True)
manifest = json.loads((source / 'manifest.json').read_text())
# The xcresult manifest's nested shape is traversed rather than tied to one Xcode minor version.
def walk(value):
    if isinstance(value, dict):
        yield value
        for child in value.values(): yield from walk(child)
    elif isinstance(value, list):
        for child in value: yield from walk(child)
for item in walk(manifest):
    name = item.get('suggestedHumanReadableName', item.get('name', ''))
    filename = item.get('exportedFileName', item.get('filename', ''))
    if not filename: continue
    for expected in ['01-home','02-session','03-overview','04-routine','05-exercise','06-history','support-plan','support-history-detail','qa-free-analytics']:
        if name.startswith(expected):
            shutil.copy2(source / filename, output / (expected + '.png'))
shutil.copy2(source / 'manifest.json', output / 'capture-provenance.json')
