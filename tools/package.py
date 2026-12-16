"""Build a deterministic normal mod ZIP; never deploy or launch the game."""
from __future__ import annotations
import sys
sys.dont_write_bytecode = True
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import shutil
import uuid
import zipfile

ROOT = Path(__file__).resolve().parents[1]
MOD = ROOT / 'mod'
IS_DCD = (MOD / 'dynamic_character_dossier').is_dir()
MOD_ID = 'mod_dynamic_character_dossier' if IS_DCD else 'mod_narrative_expansion_stage1'

def sha(raw):
    return hashlib.sha256(raw).hexdigest()

def payload(root=MOD):
    result = {}
    for path in sorted(root.rglob('*')):
        if not path.is_file():
            continue
        if not path.resolve().is_relative_to(root.resolve()):
            raise ValueError('Runtime source leaves mod directory')
        name = path.relative_to(root).as_posix()
        allowed = {'scripts','dynamic_character_dossier','gfx','ui'} if IS_DCD else {'scripts','narrative_expansion_stage1','gfx'}
        if name.split('/')[0] not in allowed or path.suffix not in ('.nut','.js','.css','.png'):
            raise ValueError('Unexpected game payload: '+name)
        result[name] = path.read_bytes()
    if not result:
        raise ValueError('Empty runtime')
    return result

def check_normal(files):
    config = files[('dynamic_character_dossier' if IS_DCD else 'narrative_expansion_stage1')+'/test_config.nut'].decode('utf-8')
    if not re.search(r'TestMode\s*=\s*false\s*;', config) or re.search(r'\btrue\b', config):
        raise ValueError('Normal package requires all test switches OFF')
    if IS_DCD and not re.search(r'Enabled\s*=\s*false', files['dynamic_character_dossier/native_batch_config.nut'].decode('utf-8')):
        raise ValueError('Normal package must disable the native batch')

def checked(command, env=None):
    run = subprocess.run([str(x) for x in command], cwd=ROOT, env=env, capture_output=True, encoding='utf-8', errors='replace', timeout=120)
    output = run.stdout + run.stderr
    if run.returncode or re.search(r'\bFAIL\b|AN ERROR HAS|COMPILE ERROR|CONTENT ERROR', output, re.I):
        raise ValueError('Build check failed: '+output[-4000:])
    return output

def package_destination(mode, output=None):
    base = (ROOT/'artifacts/packages').resolve()
    out = (Path(output) if output is not None else base/mode).resolve()
    if out == base or not out.is_relative_to(base):
        raise ValueError('Package output escaped owning repo')
    if output is not None and out.exists():
        raise ValueError('Explicit package output must be a fresh directory')
    return out

def build(args):
    sq = args.sq.resolve(strict=True)
    out = package_destination(args.mode, getattr(args, 'output', None))
    out.mkdir(parents=True, exist_ok=True)
    files = payload()
    check_normal(files)
    registration = files['scripts/!mods_preload/'+MOD_ID+'.nut'].decode('utf-8')
    version = re.search(r'Version\s*=\s*"([0-9]+\.[0-9]+\.[0-9]+)"',registration)
    if version is None:
        raise ValueError('Cannot read registration version')
    temporary = out/('compile-'+uuid.uuid4().hex)
    # Ordinary repo directory ACLs let the separate native compiler write here.
    temporary.mkdir()
    try:
        for index,name in enumerate(n for n in files if n.endswith('.nut')):
            target = Path(temporary)/f'{index}.cnut'
            checked([sq,'-c','-o',target,MOD/name])
            if not target.is_file() or not target.stat().st_size:
                raise ValueError('Compiler produced no bytecode: '+name)
        target = Path(temporary)/(MOD_ID+'.zip')
        with zipfile.ZipFile(target,'w',zipfile.ZIP_DEFLATED,compresslevel=9) as archive:
            for name,raw in files.items():
                item = zipfile.ZipInfo(name,(1980,1,1,0,0,0))
                item.create_system=0;item.external_attr=0x20;item.compress_type=zipfile.ZIP_DEFLATED
                archive.writestr(item,raw)
        with zipfile.ZipFile(target) as archive:
            if archive.namelist()!=list(files) or any(archive.read(n)!=v for n,v in files.items()):
                raise ValueError('Package payload round trip failed')
        if payload()!=files:
            raise ValueError('Runtime changed while building')
        package = out/(MOD_ID+'.zip')
        os.replace(target,package)
    finally:
        assert temporary.resolve().is_relative_to(out)
        shutil.rmtree(temporary)
    manifest = {'schema':1,'version':version.group(1),'modID':MOD_ID,'mode':args.mode,'testMode':False,'nativeBatch':False,
                'nativeAccepted':False,'package':package.name,'sha256':sha(package.read_bytes()),'bytes':package.stat().st_size,
                'payload':{n:sha(v) for n,v in files.items()}}
    (out/(package.name+'.manifest.json')).write_bytes((json.dumps(manifest,indent=2)+'\n').encode())
    print(package)
    print('SHA256 '+manifest['sha256'])
    return manifest

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--sq',type=Path,required=True)
    parser.add_argument('--game-data',type=Path)
    parser.add_argument('--mode',choices=('preview','release'),default='preview')
    parser.add_argument('--output',type=Path,help='Fresh directory inside owning artifacts/packages; preserves earlier build outputs')
    try:
        build(parser.parse_args())
    except (OSError,ValueError,subprocess.SubprocessError) as error:
        parser.exit(1,str(error)+'\n')

if __name__=='__main__':
    main()
