import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {Service} from '../src/service.mjs';
import {seed} from '../src/seed.mjs';
const schema=JSON.parse(readFileSync(new URL('../src/schema.json',import.meta.url),'utf8'));
test('bootstrap de jefatura no revela docentes de otra carrera',()=>{
 const s=Object.fromEntries(schema.tables.map(t=>[t.name,[]]));seed(s);
 s.careers.push({id:'otra',campus_id:'teh',code:'OTRA',name:'Otra carrera',active:true,predecessor_id:null});
 s.affiliations.find(a=>a.teacher_id==='demo-teacher-303').career_id='otra';
 const h=new Service(s,'u118',new Date('2026-11-30T18:00:00Z'));
 assert.ok(h.bootstrap().people['demo-teacher-209']);
 assert.equal(h.bootstrap().people['demo-teacher-303'],undefined);
 s.approval_delegations.push({id:'delegada',career_id:'otra',user_id:'u118',assigned_by:'u001',start:'2026-11-01',end:'2026-12-02',reason:'Suplencia'});
 assert.ok(h.bootstrap().people['demo-teacher-303']);
});
