import test from 'node:test';
import assert from 'node:assert/strict';
import {uuid7} from '../src/ids.mjs';
test('UUIDv7 conserva timestamp, versión, variante y unicidad',()=>{
 const now=Date.UTC(2026,10,30),ids=Array.from({length:1000},()=>uuid7(now));
 assert.equal(new Set(ids).size,1000);
 for(const id of ids){assert.match(id,/^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/);assert.equal(parseInt(id.replaceAll('-','').slice(0,12),16),now)}
 assert.ok(uuid7(now)<uuid7(now+1));assert.throws(()=>uuid7(-1),RangeError);
});
