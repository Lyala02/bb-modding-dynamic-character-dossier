"""Export and verify the unique small Unwritten Blow skill icon."""
from pathlib import Path
import argparse, hashlib, json
from datetime import date
from PIL import Image, ImageDraw, ImageOps

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'assets-source/skills/0.7.2'

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('command', choices=('export', 'check'))
    parser.add_argument('--require-approved', action='store_true')
    args = parser.parse_args()
    manifest = SOURCE / 'production-manifest.json'
    if args.command == 'export':
        master = SOURCE / 'unwritten-blow-master.png'
        image = Image.open(master).convert('RGBA')
        bounds = image.getchannel('A').point(lambda value: 255 if value >= 16 else 0).getbbox()
        image = image.crop(bounds)
        image.thumbnail((54, 54), Image.Resampling.LANCZOS)
        icon = Image.new('RGBA', (56, 56))
        icon.alpha_composite(image, ((56-image.width)//2, (56-image.height)//2))
        disabled = ImageOps.grayscale(icon).convert('RGBA')
        disabled.putalpha(icon.getchannel('A'))
        exports = []
        for name, pixels in [('dcd_unwritten_blow', icon), ('dcd_unwritten_blow_disabled', disabled)]:
            path = ROOT / 'mod/gfx/ui/skills' / (name + '.png')
            path.parent.mkdir(parents=True, exist_ok=True)
            pixels.save(path)
            exports.append({'file': path.relative_to(ROOT).as_posix(), 'sha256': digest(path), 'size': [56, 56]})
        board = Image.new('RGB', (440, 210), '#24211c')
        draw = ImageDraw.Draw(board)
        draw.text((12, 10), 'The Unwritten Blow - human art review pending', fill='white')
        for index, pixels in enumerate((icon, disabled)):
            x = 20 + index*210
            board.paste(pixels, (x, 55), pixels)
            large = pixels.resize((112, 112), Image.Resampling.NEAREST)
            board.paste(large, (x+70, 55), large)
            draw.text((x, 185), 'Enabled' if index == 0 else 'Disabled', fill='white')
        board.save(SOURCE / 'review-board.png')
        data = {'approval': 'pending', 'method': 'Built-in ImageGen master; unchanged RGBA native-size LANCZOS resampling; grayscale disabled variant.',
                'master': {'file': master.relative_to(ROOT).as_posix(), 'sha256': digest(master)}, 'exports': exports}
        manifest.write_bytes((json.dumps(data, indent=2)+'\n').encode('utf-8'))
    data = json.loads(manifest.read_text(encoding='utf-8'))
    for row in [data['master'], *data['exports']]:
        path = ROOT / row['file']
        if not path.resolve().is_relative_to(ROOT.resolve()) or digest(path) != row['sha256']:
            raise ValueError('Unwritten icon provenance changed')
        with Image.open(path) as image:
            if image.mode != 'RGBA' or ('size' in row and list(image.size) != row['size']):
                raise ValueError('Invalid native icon format')
    reviewed = hashlib.sha256(json.dumps({row['file']: row['sha256'] for row in data['exports']}, sort_keys=True, separators=(',', ':')).encode()).hexdigest()
    approval = data['approval']
    if args.require_approved:
        if not isinstance(approval, dict) or approval.get('authority') != 'human' or not approval.get('approved_by') or approval.get('reviewed_assets_sha256') != reviewed:
            raise ValueError('Unwritten icon needs exact-hash human artwork approval')
        date.fromisoformat(approval['approved_on'])
    print('PASS unwritten072 assets validated; human review remains pending' if not isinstance(approval, dict) else 'PASS unwritten072 assets validated; human-reviewed')

if __name__ == '__main__':
    main()
