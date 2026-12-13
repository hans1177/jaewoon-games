// Offline asset/trade ledger. Reuses the canonical crosswalk's Luau loader; no Roblox/Studio access.
import { createHash } from "node:crypto";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, relative } from "node:path";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import { buildProgram } from "./knowledge-tech-trade-crosswalk.mjs";

const toolsDir = dirname(fileURLToPath(import.meta.url));
const root = join(toolsDir, "..");
const shared = join(root, "src", "ReplicatedStorage", "Shared");
const services = join(root, "src", "ServerScriptService", "Services");
const args = process.argv.slice(2);
if (args.length > 1 || (args.length && args[0] !== "--summary")) {
  console.error("usage: node tools/civic-asset-trade-catalog.mjs [--summary]");
  process.exit(2);
}
const inputHashes = {};
const modules = {};
function read(file) {
  const raw = readFileSync(file);
  inputHashes[relative(root, file).split("\\").join("/")] = createHash("sha256").update(raw).digest("hex");
  return raw.toString("utf8");
}
function addModule(name, parent = shared) {
  if (modules[name]) return;
  const source = read(join(parent, name + ".luau"));
  modules[name] = source;
  for (const m of source.matchAll(/require\(script\.Parent\.([A-Za-z][A-Za-z0-9_]*)\)/g)) addModule(m[1], parent);
}

const inputs = ["Economy", "Ports", "PortBuildings", "ProductionChains", "KnowledgeTree", "KnowledgeCards", "Facilities", "AssetIds", "Harbor"];
let scratch;
try {
  for (const name of inputs) addModule(name);
  addModule("Build", services);
  addModule("Econ", services);
  for (const name of ["Trade", "Econ", "Knowledge", "Village", "View"]) read(join(services, name + ".luau"));
  read(join(shared, "PortScene.luau")); // visual eligibility discussed in docs, not executed in native lane
  const kernel = read(join(toolsDir, "civic-asset-trade-catalog.luau"));
  scratch = mkdtempSync(join(tmpdir(), "mare-civic-catalog-"));
  const program = join(scratch, "catalog.luau");
  writeFileSync(program, buildProgram(modules, kernel, args.length ? "summary" : "full"), "utf8");
  const luau = process.env.LUAU_DIR ? join(process.env.LUAU_DIR, process.platform === "win32" ? "luau.exe" : "luau") : "luau";
  const run = spawnSync(luau, [program], { encoding: "utf8", timeout: 30000, maxBuffer: 8 * 1024 * 1024, windowsHide: true });
  if (run.error) throw run.error;
  if (run.status !== 0) throw new Error("Native catalog validation failed:\n" + run.stderr);
  const data = JSON.parse(run.stdout);
  if (!data.summary || !data.checks?.length) throw new Error("Incomplete native catalog");
  console.log(JSON.stringify({ ...data, sourceSha256: inputHashes }));
} catch (e) {
  console.error(e instanceof Error ? e.message : String(e));
  process.exitCode = 1;
} finally {
  if (scratch) rmSync(scratch, { recursive: true, force: true });
}
