// One approved asset and one existing private universe; no uploads or publication.
import fs from 'node:fs/promises';
import {introspectRobloxApiKey} from './company-roblox-dedicated-experience.mjs';
const meshId='122792366216769', ownerId='11664914771', universeId='10775310508';
const key=process.env.ROBLOX_OPEN_CLOUD_API_KEY;
if(!key) throw Error('EDO_OWNER_KEY_UNAVAILABLE');
const safety=JSON.parse(await fs.readFile('company-learning/platform-release-roadmap.json','utf8'))
  .livingMotionVisualQualityContract?.assetAdaptation?.contentSafety;
if(safety?.enabled!==true || !Array.isArray(safety.blockedAssets) ||
  safety.blockedAssets.some(r=>(r.assetIds||[]).map(String).includes(meshId)))
  throw Error('EDO_ASSET_SAFETY_HOLD');
const auth=await introspectRobloxApiKey({apiKey:key});
if(!auth.enabled||auth.expired||auth.authorizedUserId!==ownerId)
  throw Error('EDO_OWNER_KEY_NOT_VERIFIED');
async function request(path,method='GET',body){
  const r=await fetch('https://apis.roblox.com'+path,{
    method,headers:{'x-api-key':key,'content-type':'application/json'},
    ...(body?{body:JSON.stringify(body)}:{}),signal:AbortSignal.timeout(25000)
  });
  if(!r.ok) throw Error('EDO_'+method+'_HTTP_'+r.status);
  return r.json();
}
const data=await request('/assets/v1/assets/'+meshId);
const creator=String(data.creationContext?.creator?.userId??'');
const status=String(data.moderationResult?.moderationState??'UNKNOWN');
const type=String(data.assetType??'UNKNOWN');
console.log('EDO_MESH_METADATA',JSON.stringify({assetId:String(data.assetId??''),creator,type,status,archived:data.state==='Archived'}));
if(String(data.assetId)!==meshId || creator!==ownerId || type!=='Mesh'
   || status!=='Approved'||data.state==='Archived')
  throw Error('EDO_MESH_METADATA_NOT_APPROVED_OR_UNVERIFIED');
// Exact grant only, idempotent if the existing universe already has the same right.
// Do not grant dependencies, other games, or open use. No retry after uncertain POST/PATCH.
const result=await request('/asset-permissions-api/v1/assets/permissions','PATCH',{
  subjectType:'Universe',subjectId:universeId,action:'Use',
  requests:[{assetId:Number(meshId),grantToDependencies:false}]
});
if(!Array.isArray(result.successAssetIds)||!result.successAssetIds.map(String).includes(meshId)){
  const code=result.errors?.find(e=>String(e.assetId)===meshId)?.code;
  throw Error('EDO_EXACT_GRANT_NOT_CONFIRMED:'+String(code??'UNKNOWN'));
}
console.log('EDO_MESH_UNIVERSE_GRANT_CONFIRMED',meshId,universeId);
