import {rank} from './netlify/functions/rankings.mjs'
import {randomUUID} from 'node:crypto'
import assert from 'node:assert/strict'
const map=new Map(),store={setJSON:async(k,v)=>{if(!map.has(k))map.set(k,v)},get:async k=>map.get(k),list:async()=>({blobs:Array.from(map.keys(),key=>({key}))})}
const now=Date.now(),today=Math.floor(now/86400000)
async function request(data,view='Career',when=now,status=200){
 const r=await rank(new Request('https://test.invalid/?view='+view,data?{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify(data)}:{}),store,when)
 assert.equal(r.status,status);return r.json()
}
const a={id:randomUUID(),player:randomUUID(),score:18,round:1,initials:'ABC',device:'iPad',field:2,longest:41,streak:6,mode:'Career',date:today}
await request(a);await request({...a,field:100})
const b={...a,id:randomUUID(),player:randomUUID(),score:12,field:4}
const rows=await request(b)
assert.deepEqual(rows.map(x=>x.field),[4,2]);assert.equal(rows[0].mine,true)
assert(!JSON.stringify(rows).includes(a.player))
await request({...a,id:randomUUID(),field:4,score:5})
assert.deepEqual((await request()).map(x=>x.score),[18,12])
await request({...a,score:99},'Career',now,400)
await request({...a,mode:'Practice'},'Career',now,400)
await request({...a,id:randomUUID(),mode:'Daily'},'Daily')
assert.equal((await request(null,'Daily')).length,1)
assert.equal((await request(null,'Weekly',now+8*86400000)).length,0)
assert.equal((await request(null,'Longest'))[0].score,41)
assert.equal((await request(null,'Streak'))[0].score,6)
console.log('PASS ranking, ties, repeat submissions, matching initials, time windows, privacy and validation')
