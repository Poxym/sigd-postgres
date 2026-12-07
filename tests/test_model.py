import unittest,json,hashlib
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class ModelTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):cls.m=json.loads((ROOT/'modelo/chen-v2/schema.json').read_text(encoding='utf8'))
    def test_source_pdf_hash(self):
        self.assertEqual(hashlib.sha256((ROOT/'modelo/chen-v2'/self.m['source']['file']).read_bytes()).hexdigest(),self.m['source']['sha256'])
    def test_all_48_entities_have_one_mapping(self):
        entities=[t['entity'] for t in self.m['tables'] if t['entity']]
        self.assertEqual(len(entities),48);self.assertEqual(len(set(entities)),48)
    def test_foreign_keys_resolve(self):
        names={t['name']:{c['name'] for c in t['columns']} for t in self.m['tables']}
        names['django_session']={'session_key'}
        for t in self.m['tables']:
            for c in t['columns']:
                if c['ref']:
                    parent,col=c['ref'].split('.');self.assertIn(col,names[parent])
    def test_native_core_ownership(self):
        # Django crea el núcleo y, desde la rama bd/tablas-de-usuarios-en-django, las 8 tablas de la ficha de usuario.
        django={'users','roles','role_assignments','periods','universities','campuses','careers','career_campuses',
                'teacher_categories','teachers','affiliations','audit_events'}
        self.assertEqual({t['name'] for t in self.m['tables'] if t['managed_by']=='django'},django)
        sql=(ROOT/'migrations/chen/001_chen_v2.sql').read_text(encoding='utf8')
        for name in django:
            self.assertNotIn('CREATE TABLE "'+name+'"',sql)
    def test_campus_career_is_many_to_many(self):
        t=next(t for t in self.m['tables'] if t['name']=='careers');self.assertNotIn('campus_id',{c['name'] for c in t['columns']})
        bridge=next(t for t in self.m['tables'] if t['name']=='career_campuses');self.assertIn(['carrera_id','campus_id'],bridge['unique'])
    def test_weak_version_key_and_report_1_to_1(self):
        t=next(t for t in self.m['tables'] if t['name']=='document_versions')
        self.assertEqual([c['name'] for c in t['columns'] if c['pk']],['documento_id','numero'])
        r=next(t for t in self.m['tables'] if t['name']=='activity_reports');self.assertIn(['plan_documento_id'],r['unique'])
    def test_snapshot_is_independent_entity(self):
        self.assertEqual(next(t for t in self.m['tables'] if t['name']=='catalog_snapshots')['entity'],'CATÁLOGO SNAPSHOT')
    def test_multivalued_parameters_are_normalized(self):
        t=next(t for t in self.m['tables'] if t['name']=='query_parameters');self.assertEqual(len([c for c in t['columns'] if c['pk']]),3)
if __name__=='__main__':unittest.main()
