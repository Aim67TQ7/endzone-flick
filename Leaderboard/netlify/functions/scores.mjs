import { getStore } from '@netlify/blobs'

export const config = {
  path: '/api/scores',
  rateLimit: { action: 'rate_limit', aggregateBy: ['ip'], windowSize: 60, windowLimit: 40 }
}
const reply = (body,status = 200) => Response.json(body,{status,headers:{'Cache-Control':'no-store'}})

export default async function scores(request) {
  const store = getStore({name:'flick-global-v1',consistency:'strong'})
  if (request.method === 'POST') {
    if (!request.headers.get('content-type')?.startsWith('application/json') ||
      Number(request.headers.get('content-length')) > 512) return reply({},400)
    const {id,initials,score,round} = await request.json().catch(()=>null) ?? {}
    if (typeof id !== 'string' || !/^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$/i.test(id)
      || typeof initials !== 'string' || !/^[A-Z]{3}$/.test(initials)
      || !Number.isSafeInteger(score) || !Number.isSafeInteger(round) || round<1 || round>10000
      || score < 25*(round-1) || score > 30*(round-1)+27) return reply({},400)
    // One immutable record per completed run. Reposting after a timeout is safe.
    await store.set('runs/'+score+'_'+initials+'_'+id.toLowerCase(),'1',{onlyIfNew:true})
  } else if (request.method !== 'GET') return reply({},405)
  const {blobs} = await store.list({prefix:'runs/'})
  const rows = blobs.map(({key})=>{
    const [score,initials,id] = key.slice(5).split('_')
    return {score:Number(score),initials,id}
  }).sort((a,b)=>b.score-a.score || a.id.localeCompare(b.id))
  const seen = new Set()
  const top = []
  for (const row of rows) {
    if (seen.has(row.id)) continue
    seen.add(row.id)
    top.push(row)
    if (top.length === 10) break
  }
  return reply(top)
}
