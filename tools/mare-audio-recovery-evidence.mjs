import fs from 'node:fs';

// Distinguish a confirmed Roblox grant from an exact archival OGG receipt.
// The only recoverable IDs here are the owner upload run already locked in the manifest.
export function readRecoveredMareAudio(dir, tracks, receipts, universeId) {
  const file=dir+'/recovered-live-ids.json';
  if(!fs.existsSync(file))return new Map();
  const evidence=JSON.parse(fs.readFileSync(file,'utf8'));
  if(universeId!=='10775310508'
    ||evidence.status!=='ROBLOX_ID_AND_GAME_PERMISSION_VERIFIED_ORIGINAL_UPLOAD_BINARY_NOT_RECOVERED'
    ||evidence.runId!==48922977536||evidence.jobId!==150466435464||!Array.isArray(evidence.records))
    throw Error('AUDIO_RECOVERY_EVIDENCE_INVALID');
  const result=new Map(), used=new Set(), planned=new Map(tracks.map(t=>[t.name,t]));
  const receiptOwners=new Map(Object.entries(receipts).map(([name,receipt])=>[String(receipt.assetId),name]));
  for(const row of evidence.records){
    const track=planned.get(row.name), receipt=receipts[row.name], id=row.assetId;
    if(track?.registeredAssetRecovery?.runId!==evidence.runId
      ||track.registeredAssetRecovery.assetId!==id||typeof id!=='string'||!/^[1-9][0-9]*$/.test(id)
      ||id==='76106524394354'||row.assetType!=='Audio'||row.grantedUniverseId!==universeId
      ||track.license!=='CC0-1.0'||track.source!=='VERIFIED_CC0_ORIGINAL_DERIVATIVE'
      ||track.sourceSha256!==row.sourceSha256||!/^[a-f0-9]{64}$/.test(row.sourceSha256)
      ||track.sourceUrl!==row.sourceUrl||row.robloxName!==('Mare '+track.label).slice(0,50)
      ||used.has(id)||result.has(row.name)||(receipt&&String(receipt.assetId)!==id)
      ||(receiptOwners.has(id)&&receiptOwners.get(id)!==row.name))
      throw Error('AUDIO_RECOVERY_ROW_INVALID:'+String(row.name));
    used.add(id);
    if(!receipt)result.set(row.name,id);
  }
  for(const track of tracks){
    if(track.registeredAssetRecovery?.runId===evidence.runId&&!receipts[track.name]&&!result.has(track.name))
      throw Error('AUDIO_RECOVERY_EVIDENCE_INCOMPLETE:'+track.name);
  }
  return result;
}
