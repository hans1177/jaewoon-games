// Offline knowledge/technology/trade data export for Mare maintainers. No Studio/Roblox services.
import { createHash } from "node:crypto";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { basename, dirname, join, relative } from "node:path";
import { spawnSync } from "node:child_process";
import { fileURLToPath, pathToFileURL } from "node:url";

const folder = dirname(fileURLToPath(import.meta.url));
const game = join(folder, "..");
const shared = join(game, "src", "ReplicatedStorage", "Shared");
const services = join(game, "src", "ServerScriptService", "Services");
const modulePaths = {
  KnowledgeTree: join(shared, "KnowledgeTree.luau"),
  KnowledgeCards: join(shared, "KnowledgeCards.luau"),
  KnowledgeTaxonomy: join(shared, "KnowledgeTaxonomy.luau"),
  MilitaryCards: join(shared, "MilitaryCards.luau"),
  KnowledgeRegionalResearch: join(shared, "KnowledgeRegionalResearch.luau"),
  KnowledgeWiki: join(shared, "KnowledgeWiki.luau"),
  Sites: join(shared, "Sites.luau"),
  Ports: join(shared, "Ports.luau"),
  ProductionChains: join(shared, "ProductionChains.luau"),
  Economy: join(shared, "Economy.luau"),
  MineHydrology: join(shared, "MineHydrology.luau"),
  Voyage: join(shared, "Voyage.luau"),
  StartingInfrastructure: join(shared, "StartingInfrastructure.luau"),
  WorldExpo: join(shared, "WorldExpo.luau"),
  AlternateHistory: join(shared, "AlternateHistory.luau"),
  AlternateHistoryEvents: join(shared, "AlternateHistoryEvents.luau"),
  AlternateHistoryFieldEvents: join(shared, "AlternateHistoryFieldEvents.luau"),
  FirstAdoptionSupply: join(shared, "FirstAdoptionSupply.luau"),
  FirstTechnologyResearch: join(shared, "FirstTechnologyResearch.luau"),
  KnowledgeQuizExpansion: join(shared, "KnowledgeQuizExpansion.luau"),
  PortEras: join(shared, "PortEras.luau"),
  CivicPoliticalLayers: join(shared, "CivicPoliticalLayers.luau"),
  Nations: join(shared, "Nations.luau"),
  Regions: join(shared, "Regions.luau"),
  Harbor: join(shared, "Harbor.luau"),
  Facilities: join(shared, "Facilities.luau"),
  Tech: join(shared, "Tech.luau"),
  Ships: join(shared, "Ships.luau"),
  Skills: join(shared, "Skills.luau"),
  Scholars: join(shared, "Scholars.luau"),
  TradeMath: join(shared, "TradeMath.luau"),
  Knowledge: join(services, "Knowledge.luau"),
  TheatreExchange: join(services, "TheatreExchange.luau"),
  Econ: join(services, "Econ.luau"),
  Research: join(services, "Research.luau"),
  WorldFirstTechnology: join(services, "WorldFirstTechnology.luau"),
  Pace: join(services, "Pace.luau"),
};
const sourcesPinnedOnly = [
  join(services, "Trade.luau"), join(services, "Sailing.luau"), join(services, "Perk.luau"),
  join(services, "Shipyard.luau"), join(services, "Battle.luau"), join(services, "State.luau"),
  join(services, "View.luau"),
];

const loader = String.raw`
local modules, busy = {}, {}
local loadModule
local mockParent = setmetatable({}, { __index = function(_,name) return name end })
loadModule = function(name)
	if modules[name] then return modules[name] end
	assert(sources[name] and not busy[name], "unexpected or circular dependency: " .. tostring(name))
	busy[name] = true
	local chunk = assert(loadstring(sources[name],name))
	setfenv(chunk, setmetatable({ require = loadModule, script = { Parent = mockParent } }, { __index = getfenv(0) }))
	local result = chunk()
	assert(result ~= nil, "no module data: " .. name)
	modules[name] = result
	busy[name] = nil
	return result
end
`;

function quoteLuau(s) {
  let eq = "=";
  while (s.includes("]" + eq + "]")) eq += "=";
  return "[" + eq + "[\n" + s + "\n]" + eq + "]";
}

export function buildProgram(sources, kernel, mode = "full") {
  if (!["full", "summary"].includes(mode)) throw new Error("Bad output mode");
  const lines = ["local outputMode = " + JSON.stringify(mode), "local sources = {"];
  for (const [name, source] of Object.entries(sources)) {
    if (!/^[A-Za-z][A-Za-z0-9_]*$/.test(name)) throw new Error("Bad module name");
    lines.push(name + " = " + quoteLuau(source) + ",");
  }
  lines.push("}", loader, kernel);
  return lines.join("\n");
}

export function generate(mode = "full") {
  const hash = {};
  const source = {};
  function read(file) {
    const raw = readFileSync(file);
    hash[relative(game, file).split("\\").join("/")] = createHash("sha256").update(raw).digest("hex");
    return raw.toString("utf8");
  }
  for (const [name, file] of Object.entries(modulePaths)) source[name] = read(file);
  for (const path of sourcesPinnedOnly) read(path);
  const catalogue = JSON.parse(read(join(game, "docs", "technology_facility_ledger.json")));
  const kernel = read(join(folder, "knowledge-tech-trade-crosswalk.luau"));
  const scratch = mkdtempSync(join(tmpdir(), "mare-knowledge-audit-"));
  try {
    const program = join(scratch, "crosswalk.luau");
    writeFileSync(program, buildProgram(source, kernel, mode), "utf8");
    const luau = process.env.LUAU_DIR ? join(process.env.LUAU_DIR, process.platform === "win32" ? "luau.exe" : "luau") : "luau";
    const result = spawnSync(luau, [program], { encoding: "utf8", timeout: 30_000, maxBuffer: 8 * 1024 * 1024, windowsHide: true });
    if (result.error) throw result.error;
    if (result.status !== 0) throw new Error("Crosswalk assertions failed:\n" + result.stderr);
    const data = JSON.parse(result.stdout.trim());
    if (!data.summary || !Array.isArray(data.unverifiedReferences)) throw new Error("Crosswalk output is incomplete");
    const verified = data.runtimeCoverage;
    const rows = catalogue.technologies;
    if (catalogue.activeAtRuntime !== false || rows.length !== 220 ||
        new Set(rows.map(r => r.id)).size !== rows.length || !verified) {
      throw new Error("Design catalogue must remain distinct from production city technologies");
    }
    const baseline = rows.filter(r => r.implementation === "existing_city_tech_baseline").map(r => r.id).sort();
    if (JSON.stringify(baseline) !== JSON.stringify([...verified.baselineCityIds].sort()) ||
        rows.filter(r => r.implementation === "design_candidate_inactive").length !== 207 ||
        verified.localizedCity.some(t => rows.some(r => r.id === t.id))) {
      throw new Error("Design catalogue baseline or local technology scope does not match current game code");
    }
    // The design JSON remains descriptive and never drives simulation. Overlay exact runtime IDs in the export.
    const liveCityIds = new Set([
      ...verified.baselineCityIds, ...verified.localizedCity.map(t => t.id), ...verified.industrialCity.map(t => t.id),
      ...verified.municipalFacility.map(t => t.id),
    ]);
    const cataloguedRuntimeIds = rows.filter(row => liveCityIds.has(row.id)).map(row => row.id).sort();
    return {
      ...data,
      runtimeCoverage: {
        ...verified,
        catalogued: rows.length,
        cataloguedRuntimeIds,
        catalogueOnly: rows.length - cataloguedRuntimeIds.length,
        studioObserved: null,
        deploymentVerified: null,
      },
      sourceSha256: hash,
    };
  } finally {
    rmSync(scratch, { recursive: true, force: true });
  }
}

if (process.argv[1] && pathToFileURL(process.argv[1]).href === import.meta.url) {
  const args = process.argv.slice(2);
  if (args.length > 1 || (args.length && args[0] !== "--summary")) {
    console.error("Usage: node " + basename(import.meta.filename ?? "knowledge-tech-trade-crosswalk.mjs") + " [--summary]");
    process.exitCode = 2;
  } else {
    try {
      const result = generate(args.length ? "summary" : "full");
      console.log(JSON.stringify(result));
      if (result.unverifiedReferences.length) process.exitCode = 1;
    } catch (error) {
      console.error(error instanceof Error ? error.message : String(error));
      process.exitCode = 1;
    }
  }
}
