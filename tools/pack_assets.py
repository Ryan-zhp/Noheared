"""与 Godot PropCatalog 相同：覆盖只在这一份案件中生效。"""
import json
from pathlib import Path

SHARED = Path(__file__).resolve().parents[1] / 'game/art'


def catalog_for(case_dir):
    base = json.loads((SHARED / 'props/catalog.json').read_text())
    local = Path(case_dir) / 'props/catalog.json'
    if local.is_file():
        for key, row in json.loads(local.read_text()).items():
            base[key] = {'block': row.get('mount') != 'wall', 'rug': False, **row}
    return base
