"""Export the approved full medal/frame independently; never composite their rims."""
from pathlib import Path
import argparse, hashlib, json
from datetime import date
from PIL import Image, ImageDraw
ROOT=Path(__file__).resolve().parents[1]
SOURCE=ROOT/'assets-source/milestones/apocryphal-0.7.0'
MASTERS={'beyond-the-last-tale-concept-v2.png':'eadc878573614e52c549e7cf13245710d3efffc893d3b875e93876ac3e609fc6','apocryphal-frame-concept-v2.png':'e0631e63778bc37681588797192f259a89ef2b1f34979e5835a10cafaba6ea98'}
def digest(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def main():
    parser=argparse.ArgumentParser();parser.add_argument('command',choices=['export','check']);parser.add_argument('--require-approved',action='store_true');args=parser.parse_args()
    for name,expected in MASTERS.items():
        if digest(SOURCE/'research'/name)!=expected:raise ValueError('Approved master changed')
    manifest=SOURCE/'production-manifest.json'
    if args.command=='export':
        out=ROOT/'mod/gfx/ui/milestones/dcd_070';out.mkdir(parents=True,exist_ok=True);rows=[]
        board=Image.new('RGB',(700,260),'#24211c');draw=ImageDraw.Draw(board)
        for i,(source,name) in enumerate([(SOURCE/'research'/list(MASTERS)[0],'beyond_the_last_tale'),(SOURCE/'research'/list(MASTERS)[1],'apocryphal_frame')]):
            for j,size in enumerate([56,112]):
                image=Image.open(source).convert('RGBA').resize((size,size),Image.Resampling.LANCZOS)
                path=out/(name+('' if size==112 else '_56')+'.png');image.save(path)
                rows.append({'file':path.relative_to(ROOT).as_posix(),'sha256':digest(path),'size':[size,size]})
                board.paste(image,(30+i*350+j*130,80),image);draw.text((30+i*350+j*130,50),str(size)+' px',fill='white')
            draw.text((20+i*350,15),name,fill='white')
        board.save(SOURCE/'production-review-board.png')
        manifest.write_text(json.dumps({'approval':'pending','method':'Independent unchanged-master RGBA resampling; no double rim/centre extraction.','exports':rows},indent=2)+'\n',encoding='utf-8')
    data=json.loads(manifest.read_text())
    for row in data['exports']:
        path=ROOT/row['file']
        if not path.resolve().is_relative_to(ROOT) or digest(path)!=row['sha256']:raise ValueError('Apocryphal export changed')
        with Image.open(path) as image:
            if image.mode!='RGBA' or list(image.size)!=row['size']:raise ValueError('Invalid Apocryphal export')
    bound={row['file']:row['sha256'] for row in data['exports']}
    reviewed=hashlib.sha256(json.dumps(bound,sort_keys=True,separators=(',',':')).encode()).hexdigest()
    approval=data.get('approval')
    if args.require_approved:
        if not isinstance(approval,dict) or approval.get('authority')!='human' or not approval.get('approved_by') or approval.get('reviewed_assets_sha256')!=reviewed:
            raise ValueError('Apocryphal production exports need exact-hash human approval')
        date.fromisoformat(approval['approved_on'])
    print('PASS apocryphal070 assets: '+('human-reviewed' if isinstance(approval,dict) else str(approval)))
if __name__=='__main__':main()
