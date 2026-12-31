import {getStore} from '@netlify/blobs'
import {createHash} from 'node:crypto'
export const config={path:'/api/rankings',rateLimit:{action:'rate_limit',aggregateBy:['ip'],windowLimit:40,windowSize:60}}
const send=(data,status=200)=>Response.json(data,{status,headers:{'Cache-Control':'no-store'}})
const uuid=/^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$/i
const integer=(n,min,max)=>Number.isSafeInteger(n)&&n>=min&&n<=max
const metrics=['Career','Best','Weekly','Daily','Longest','Streak']
export async function rank(req,store,now=Date.now()){
 const day=Math.floor(now/86400000)
 const view=new URL(req.url).searchParams.get('view')||'Career'
 if(!metrics.includes(view))return send({},400)
 let mine
 if(req.method==='POST'){
  if(!req.headers.get('content-type')?.startsWith('application/json'))return send({},400)
  const text=await req.text()
  if(text.length>800)return send({},400)
  let item
  try{item=JSON.parse(text)}catch{return send({},400)}
  const {id,player,initials,score,round,field,device,mode,longest,streak,date}=item||{}
  if(typeof id!=='string'||!uuid.test(id)||typeof player!=='string'||!uuid.test(player)
   || typeof initials!=='string'||!/^[A-Z]{3}$/.test(initials)
   || !['iPhone','iPad','Watch','TV','Web'].includes(device)
   || !['Career','Endless','Daily','Championship','Sudden death'].includes(mode)
   || !integer(round,1,1000000)||!integer(field,1,1000000)||!integer(score,25*(round-1),30*round)
   || !integer(streak,0,10000000)||!integer(longest,0,58)||!integer(date,0,day+1)
   || (mode==='Daily' && round!==1)||(mode==='Championship'&&round>3))return send({},400)
  mine=createHash('sha256').update(player.toLowerCase()).digest('hex')
  // A retry cannot add a run or refresh its original posting date.
  const key=['runs',mine,id.toLowerCase()].join('/')
  await store.setJSON(key,{id:id.toLowerCase(),initials,field,device,mode,score,longest,streak,day,date,at:now},{onlyIfNew:true})
 }else if(req.method!=='GET')return send({},405)
 const {blobs}=await store.list({prefix:'runs/'})
 const players=new Map()
 const metric=view==='Longest'?'longest':view==='Streak'?'streak':'score'
 for(let start=0;start<blobs.length;start+=16){
  await Promise.all(blobs.slice(start,start+16).map(async({key})=>{
   const r=await store.get(key,{type:'json'})
   if(!r||view==='Daily'&&(r.mode!=='Daily'||r.date!==day||r.day!==day)||view==='Weekly'&&r.day<day-6)return
   const player=key.split('/')[1]
   const old=players.get(player)
   const value=r[metric]
   if(!old || value>old.score || value===old.score && r.at>old.at){
     players.set(player,{id:r.id,initials:r.initials,device:r.device,score:value,field:Math.max(old?.field||1,r.field),at:r.at,mine:player===mine})
   }else old.field=Math.max(old.field,r.field)
  }))
 }
 return send([...players.values()].sort((a,b)=>(view==='Career'?b.field-a.field:0)||b.score-a.score||a.id.localeCompare(b.id)).slice(0,100).map(({at,...r})=>r))
}
export default req=>rank(req,getStore({name:'flick-players-v2',consistency:'strong'}))
