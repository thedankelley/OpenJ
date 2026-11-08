import sys,pathlib,tempfile,json,zipfile,unittest,shutil
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]/'tools'))
from validate_pack import validate,Invalid,parse,validate_episode
SAMPLE=pathlib.Path(__file__).resolve().parents[1]/'data/packs/sample_original'
class Packs(unittest.TestCase):
 def setUp(self): self.temp=tempfile.TemporaryDirectory();self.root=pathlib.Path(self.temp.name)
 def tearDown(self): self.temp.cleanup()
 def zipped(self,extra=None):
  p=self.root/'test.openjpack'
  with zipfile.ZipFile(p,'w',zipfile.ZIP_DEFLATED) as z:
   for f in SAMPLE.rglob('*'):
    if f.is_file():z.write(f,str(f.relative_to(SAMPLE)))
   if extra:
    for name,data in extra.items():z.writestr(name,data)
  return p
 def test_sample(self): self.assertEqual(validate(SAMPLE)['clues'],61)
 def test_archive_roundtrip(self): self.assertTrue(validate(self.zipped(),self.root/'data')['installed'])
 def test_traversal(self):
  with self.assertRaises(Invalid):validate(self.zipped({'../bad.json':'{}'}))
 def test_executable(self):
  with self.assertRaises(Invalid):validate(self.zipped({'bad.exe':'bad'}))
 def test_bomb(self):
  with self.assertRaises(Invalid):validate(self.zipped({'huge.json':'x'*2_000_001}))
 def test_invalid_utf8(self):
  with self.assertRaises(Invalid):parse(b'\xff','bad')
 def test_broken_json(self):
  with self.assertRaises(Invalid):parse(b'{','bad')
 def test_duplicate_property(self):
  with self.assertRaises(Invalid):parse(b'{"id":1,"id":2}','bad')
 def test_missing_answer(self):
  e=json.loads((SAMPLE/'episodes/episode_0001.json').read_text());del e['rounds'][0]['categories'][0]['clues'][0]['canonical_answer']
  with self.assertRaises(Invalid):validate_episode(e)
 def test_duplicate_id(self):
  e=json.loads((SAMPLE/'episodes/episode_0001.json').read_text());e['rounds'][0]['categories'][0]['clues'][1]['id']=e['rounds'][0]['categories'][0]['clues'][0]['id']
  with self.assertRaises(Invalid):validate_episode(e)
 def test_unknown_schema(self):
  shutil.copytree(SAMPLE,self.root/'pack');m=self.root/'pack/manifest.json';d=json.loads(m.read_text());d['schema_version']='99';m.write_text(json.dumps(d))
  with self.assertRaises(Invalid):validate(self.root/'pack')
 def test_failed_import_has_no_index(self):
  p=self.zipped({'../bad.json':'{}'})
  with self.assertRaises(Invalid):validate(p,self.root/'data')
  self.assertFalse((self.root/'data/collections.json').exists())
if __name__=='__main__':unittest.main()
