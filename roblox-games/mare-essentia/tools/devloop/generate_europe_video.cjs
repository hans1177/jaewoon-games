// Build a native Studio capture script for one existing European parade wave.
// No gameplay, runner-workflow or recording policy change.
const fs = require("node:fs");
const path = require("node:path");
const crypto = require("node:crypto");
function makeProfile(plan,wave,lua) {
  const steps=[{type:"wait",ms:22000}];
  const q=(s)=>JSON.stringify(s);
  const client=(label,code,timeoutMs=45000)=>steps.push({type:"luau",ctx:"Client",label,timeoutMs,code});
  const server=(label,code)=>steps.push({type:"luau",ctx:"Server",label,code});
  const core = 'local R=game:GetService("RunService") assert(R:IsStudio() and R:IsServer(),"EUROPE_VIDEO_SERVER_ONLY") ' +
    'local s=assert(game:GetService("ServerScriptService"):FindFirstChild("Server"),"EUROPE_VIDEO_SERVER_MOUNT") ' +
    'local core=assert(s:FindFirstChild("Core"),"EUROPE_VIDEO_CORE") ' +
    'local loader=assert(s:FindFirstChild("AssetLoader"),"EUROPE_VIDEO_ASSET_LOADER") ' +
    'assert(core:IsA("Script") and loader:IsA("Script") and not loader.Disabled,"EUROPE_VIDEO_ASSET_CONTEXT") ' +
    'local key="MareAssetPort_StudioSurvey" ';
  server("europe_video_priority_free",core+'assert(core:GetAttribute(key)==nil,"EUROPE_VIDEO_PRIORITY_IN_USE") return "EUROPE_VIDEO_PRIORITY_READY"');
  client("europe_video_stage",lua,90000);
  for (const port of wave.ports) {
    server("europe_video_priority_"+port,core+'local id='+q(port)+
      ' assert(require(game:GetService("ReplicatedStorage").Shared.Ports).Ports[id],"EUROPE_VIDEO_PRIORITY_PORT") core:SetAttribute(key,id) return "EUROPE_VIDEO_PRIORITY:"..id');
    for (const tier of plan.levels) {
      const stem="europe_"+port+"_l"+tier;
      client(stem+"_summon","return _G.MareEuropeVideo.build("+q(port)+","+tier+")",90000);
      steps.push({type:"wait",ms:tier===1?4500:2000},{type:"capture",name:stem+"_actual_port"});
      client(stem+"_roster_and_exteriors","return _G.MareEuropeVideo.census()",60000);
      if (tier===1) {
        client(stem+"_all_actors_one_stage","return _G.MareEuropeVideo.lineup()",60000);
        steps.push({type:"wait",ms:4500});
      }
      for(let at=1;at<=180;at+=12) client(stem+"_wardrobe_"+at,"return _G.MareEuropeVideo.clothes("+at+","+Math.min(180,at+11)+")",65000);
      for(let at=1;at<=168;at+=12) client(stem+"_facades_"+at,"return _G.MareEuropeVideo.exteriors("+at+","+Math.min(168,at+11)+")",60000);
      client(stem+"_record_outcome","return _G.MareEuropeVideo.finishPort()");
    }
  }
  server("europe_video_restore_priority",core+'core:SetAttribute(key,nil) return "EUROPE_VIDEO_PRIORITY_RESTORED"');
  client("europe_video_cleanup","return _G.MareEuropeVideo.finish()");
  return steps;
}

if (require.main === module) {
  const [waveId = "britain_first", output] = process.argv.slice(2);
  const cwd = __dirname;
  const plan = JSON.parse(fs.readFileSync(path.join(cwd, "europe-video-plan.json"), "utf8"));
  const wave = plan.waves.find(row => row.id === waveId);
  if (!wave || !output) {
    process.stderr.write("Usage: node generate_europe_video.cjs " + plan.waves.map(row => row.id).join("|") + " OUTPUT_JSON\n");
    process.exitCode = 2;
  } else {
    // [등록 원본 증거] 실제 로컬 바이트와 정식 등록 영수증이 일치하는 경우만 포함.
    const game = path.resolve(cwd, "../..");
    const repo = path.resolve(game, "../..");
    const registry = JSON.parse(fs.readFileSync(path.join(game, "assets-registered.json"), "utf8"));
    const entries = [];
    for (const [key, row] of Object.entries(registry.assets || {}).sort(([a],[b])=>a.localeCompare(b))) {
      if (!/^People\/[A-Za-z0-9_]+$/.test(key) || row.usePermissionGranted !== true ||
          !/^[0-9a-f]{64}$/.test(row.sourceSha256 || "") || !/^[1-9][0-9]*$/.test(String(row.assetId)) ||
          typeof row.source !== "string" || !row.source.startsWith("roblox-games/mare-essentia/assets/")) continue;
      const source = path.resolve(repo,row.source);
      if (!source.startsWith(path.join(game,"assets")+path.sep)) continue;
      try {
        if (!fs.lstatSync(source).isFile()) continue;
        if (crypto.createHash("sha256").update(fs.readFileSync(source)).digest("hex") !== row.sourceSha256) continue;
      } catch { continue; }
      entries.push("["+JSON.stringify(key)+"]={assetId="+JSON.stringify(String(row.assetId))+",sha256="+JSON.stringify(row.sourceSha256)+"}");
    }
    const marker = "local registeredOrigins = {} -- MARE_REGISTERED_ORIGINS";
    const template = fs.readFileSync(path.join(cwd, "europe-video-gallery.luau"), "utf8");
    if (template.split(marker).length !== 2) throw new Error("MARE_REGISTERED_ORIGINS_MARKER");
    const luau = template.replace(marker, () => "local registeredOrigins = {"+entries.join(",")+"}");
    fs.writeFileSync(output,"[\n"+makeProfile(plan,wave,luau).map(row=>"  "+JSON.stringify(row)).join(",\n")+"\n]\n");
  }
}
module.exports = { makeProfile };
