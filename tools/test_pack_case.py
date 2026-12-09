import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from zipfile import ZipFile
from pack_assets import catalog_for
from furnish import furnish_room


class PackTests(unittest.TestCase):
    def test_pack_and_invalid_input(self):
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp)
            cli = [sys.executable, str(Path(__file__).with_name('pack_case.py'))]
            case = Path(__file__).resolve().parents[1] / 'game/cases/case0'
            subprocess.run(cli + [str(case), '--out', tmp], check=True, capture_output=True)
            with ZipFile(out/'case0.zip') as pack:
                self.assertIn('art/poster.jpg', pack.namelist())
                self.assertNotIn('case.play', pack.namelist())
            (out/'case.json').write_text('{"id":"../bad"}')
            self.assertEqual(subprocess.run(cli+[tmp,'--out',tmp],capture_output=True).returncode,1)
            self.assertEqual(list(out.glob('*.zip')), [out/'case0.zip'])

    def test_local_wall_catalog(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp)/'props/catalog.json'
            path.parent.mkdir()
            path.write_text(json.dumps({'clock':{'mount':'wall','size':[12,12]}}))
            catalog = catalog_for(tmp)
            room = {'name':'厅','floor':0,'polygon':[[0,0],[500,0],[500,500],[0,500]]}
            props = furnish_room('fixture',room,{'map':{'doors':[]}},catalog)
            self.assertTrue(any(p['type']=='clock' and 'wall' in p for p in props))
