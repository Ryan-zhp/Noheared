#!/usr/bin/env python3
"""校验案件运行时文件并原子生成数据包，不收录编辑器产物。"""
import argparse
import json
import os
from pathlib import Path
import tempfile
import zipfile

import pacing
from pack_assets import catalog_for, SHARED


def safe(name, *, leaf=False):
    if not isinstance(name, str) or any(c in name for c in '\\:*?"<>|') or any(x in ('', '.', '..') for x in name.split('/')) or leaf and '/' in name:
        raise ValueError(f'路径不合法：{name!r}')
    return name


def collect(root, with_source):
    files = {}
    def include(name, required=True):
        path = root / safe(name)
        if root not in path.resolve().parents or any(p.is_symlink() for p in [path, *path.parents] if p.is_relative_to(root)):
            raise ValueError(f'路径不合法：{name}')
        if path.is_file():
            if path.stat().st_size > 64 * 1024**2: raise ValueError(f'文件太大：{name}')
            files[name] = path
            return True
        if required: raise ValueError(f'找不到 {name}')
        return False

    include('case.json')
    data = json.loads(files['case.json'].read_text())
    ident = safe(data['id'], leaf=True)
    if data.get('format', 1) > 1: raise ValueError('需要更新游戏')
    if with_source: include('case.play', False)
    for row in data.get('voice_lines', []) + data.get('sfx', []):
        if audio := row.get('audio'):
            if not audio.endswith('.ogg'): raise ValueError(f'不是 OGG：{audio}')
            include(audio)
    for stem in ['art/poster','art/screen', *['art/portraits/'+safe(c['id'],leaf=True) for c in data['characters']]]:
        for ext in ('.jpg','.png'): include(stem+ext,False)
    def image(folder, shared, name):
        if not name: return
        safe(name, leaf=True)
        for ext in ('.jpg','.png'):
            if include(f'{folder}/{name}{ext}',False): return
        if not any((SHARED/shared/(name+ext)).is_file() for ext in ('.jpg','.png')): raise ValueError(f'找不到 {folder}/{name}')
    include('props/catalog.json', False)
    catalog = catalog_for(root)
    m = data['map']
    for prop in m.get('props', []):
        name = safe(prop['type'],leaf=True)
        if name not in catalog: raise ValueError(f'找不到家具 {name}')
        image('props','props',name)
    for name in json.loads(files['props/catalog.json'].read_text()) if 'props/catalog.json' in files else ():
        image('props','props', name)
    for room in m['rooms']:
        for field,kind in [('floor_material','floors'),('wall_material','walls')]: image('materials/'+kind,kind, room.get(field))
    image('materials/exterior','exterior',m.get('backdrop'))
    image('stairs','stairs',m.get('stair_style'))
    for door in m.get('doors',[]):
        if style := door.get('style'):
            for suffix in ('_open','_closed'): image('doors','doors',style+suffix)
    errors, warnings = pacing.check(data)
    if errors: raise ValueError('; '.join(errors))
    for warning in warnings: print('WARN:',warning)
    return ident, files


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('case', type=Path)
    ap.add_argument('--out', type=Path, default=Path('dist'))
    ap.add_argument('--with-source', action='store_true')
    args = ap.parse_args()
    try:
        ident, files = collect(args.case.resolve(), args.with_source)
        args.out.mkdir(parents=True, exist_ok=True)
        out = args.out / (ident+'.zip')
        with tempfile.NamedTemporaryFile(dir=args.out, delete=False) as handle: tmp = Path(handle.name)
        try:
            with zipfile.ZipFile(tmp, 'w', zipfile.ZIP_DEFLATED, allowZip64=False) as archive:
                for name,path in sorted(files.items()): archive.write(path,name)
            if tmp.stat().st_size > 1024**3: raise ValueError('zip 超过 1 GB')
            os.replace(tmp,out)
        finally: tmp.unlink(missing_ok=True)
        print(out)
        return 0
    except (ValueError, OSError, KeyError, IndexError, TypeError, AttributeError, zipfile.LargeZipFile) as exc:
        print(f'ERROR: {exc}')
        return 1


if __name__ == '__main__':
    raise SystemExit(main())
