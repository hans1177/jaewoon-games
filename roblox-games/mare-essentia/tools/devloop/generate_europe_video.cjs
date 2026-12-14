// Build a native Studio capture script for one existing European parade wave.
// No gameplay, runner-workflow or recording policy change.
const fs = require("node:fs");
const path = require("node:path");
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
    const luau = fs.readFileSync(path.join(cwd, "europe-video-gallery.luau"), "utf8");
    fs.writeFileSync(output,"[\n"+makeProfile(plan,wave,luau).map(row=>"  "+JSON.stringify(row)).join(",\n")+"\n]\n");
  }
}
module.exports = { makeProfile };
