// Verifies the internal fusion backlog against a source-generated crosswalk, not any player data.
import { readFileSync } from "node:fs";
import { fileURLToPath, pathToFileURL } from "node:url";

const roles = new Set(["reported_sale", "technology_resource", "processed_output", "regional_brand", "registered_context"]);
const endpoints = new Set([
  "Discovery.StudyKnowledgeCard", "Knowledge.ReportKnowledge", "Economy.technologyStatus", "Economy.adoptTechnologies",
  "Economy.buildingTargets", "Economy.stepIndustries", "Economy.industryStage", "Econ.teach", "Village.discFacilities",
  "View.codex", "Trade.Buy", "Trade.Sell", "Sailing.Sail", "KnowledgeTree.RegionGates", "Shipyard.BuyShip",
  "Facility.BuyInsurance", "Diplomacy.DiploPass", "Diplomacy.DiploGift", "Diplomacy.DiploAid", "ScholarResearch.settle",
  "Research.Research",
]);
function assert(condition, message) {
  if (!condition) throw new Error(message);
}
function index(list, key = "id") {
  assert(Array.isArray(list), "missing catalog collection: " + key);
  const m = new Map();
  for (const item of list) {
    assert(typeof item[key] === "string" && !m.has(item[key]), "missing/repeated unique key: " + key);
    m.set(item[key], item);
  }
  return m;
}

// Design fixture only. A future existing server action would source this data from authoritative state,
// re-check native restrictions and save any completion atomically. There is no game import or mutation here.
export function evaluateDossierFixture(path, state) {
  if (state.completed?.[path.id] === true) return { status: "already_completed" };
  if (state.portId !== path.portId) return { status: "wrong_port" };
  if (!Number.isInteger(state.year) || state.year < (path.minReviewYear ?? 1)) return { status: "too_early" };
  if (state.nativeContextReady !== true) return { status: "native_context_blocked" };
  const missing = path.proofs.filter(p => state.reported?.[p.card] !== true).map(p => p.card);
  if (missing.length) return { status: "missing_reports", missing };
  return { status: "ready_without_grant" };
}

export function validatePlan(plan, catalog) {
  assert(plan.schemaVersion === 1 && plan.activation === "design_only_none_enabled", "must remain design-only");
  assert(plan.scope === "internal_development_fixture_no_player_global_tree" && plan.pathRule?.logic === "all",
    "must remain local and all-required");
  assert(catalog.schemaVersion === 1 && catalog.unverifiedReferences?.length === 0, "invalid or unresolved source crosswalk");
  const paths = index(plan.paths);
  assert(paths.size >= 8 && paths.size <= 12, "expected 8 to 12 implementable paths");
  const cards = index(catalog.knowledgeCards);
  const disciplines = index(catalog.disciplines);
  const ports = index(catalog.trade?.ports);
  const goods = index(catalog.trade?.goods);
  const recipes = index(catalog.trade?.recipes);
  const city = index(catalog.worldEconomyTechnologies);
  const personal = index(catalog.playerResearch);
  const brands = index(catalog.trade?.brands, "declaredId");
  const diverse = new Set();
  const candidateCardIds = new Set();
  const seenGoods = new Set();
  const foundTech = new Set();
  const count = { paths: paths.size, requiredProofs: 0, verifiedNextCardRefs: 0, proposalsNotInLiveCardRegistry: 0,
    exactTradeEdges: 0, techReferences: 0, gateChecks: 0 };
  for (const path of paths.values()) {
    assert(path.id.match(/^[a-z][a-z_]+$/) && path.title && path.entry && ports.has(path.portId), "invalid local path: " + path.id);
    assert(path.policy?.active === false && path.policy.grant === "none_until_independent_implementation"
      && path.policy.legacyUnlock === "unchanged" && path.policy.statOrMarketDelta === null && path.policy.relationshipDelta === null,
    "unapproved effect in " + path.id);
    assert(path.current && path.proposed && path.test, "missing implementation notes: " + path.id);
    assert(path.minReviewYear === null || (Number.isInteger(path.minReviewYear) && path.minReviewYear >= 1450 && path.minReviewYear <= 1799),
      "non-period milestone: " + path.id);
    assert(path.proofs.length >= 2 && path.proofs.length <= 4, "invalid proof count: " + path.id);
    const distinct = new Set(), sameCard = new Set();
    for (const proof of path.proofs) {
      const card = cards.get(proof.card);
      assert(proof.requires === "reported" && proof.why && card?.reportDiscipline === proof.discipline,
        "proof must be an exact active report in its native subject: " + proof.card);
      const subject = disciplines.get(proof.discipline);
      assert(subject?.researchStatus === "active", "proof subject not active: " + proof.discipline);
      assert(!sameCard.has(proof.card) && !distinct.has(proof.discipline), "duplicate proof/subject: " + path.id);
      assert(!card.earliestDiscoveryYear || (path.minReviewYear ?? 0) >= card.earliestDiscoveryYear,
        "proposed dossier earlier than its source card: " + proof.card);
      diverse.add(subject.domain);
      sameCard.add(proof.card); distinct.add(proof.discipline); count.requiredProofs++;
    }
    if (path.next.status === "existing_reference") {
      assert(cards.has(path.next.id) && !sameCard.has(path.next.id), "invalid existing continuation: " + path.id);
      count.verifiedNextCardRefs++;
    } else {
      assert(path.next.status === "proposed_new_knowledge" && /^fusion_[a-z_]+$/.test(path.next.id)
        && !cards.has(path.next.id) && !candidateCardIds.has(path.next.id), "candidate accidentally already active or duplicate: " + path.id);
      candidateCardIds.add(path.next.id);
      count.proposalsNotInLiveCardRegistry++;
    }
    assert(path.next.note, "continuation must distinguish the native route: " + path.id);
    for (const [which, items] of [[city, path.cityTech], [personal, path.personalTech]]) {
      assert(new Set(items).size === items.length, "duplicate tech association");
      for (const node of items) {
        assert(which.has(node), "missing or wrong-scope technology: " + node);
        foundTech.add(node); count.techReferences++;
      }
    }
    for (const facility of path.localFacilities) assert(disciplines.get(facility)?.researchStatus === "active",
      "invalid facility subject: " + facility);
    assert(path.integrations.length >= 3 && path.integrations.every(x => endpoints.has(x)), "unknown integration: " + path.id);
    for (const edge of path.goods) {
      assert(goods.has(edge.id) && roles.has(edge.role), "created or mistyped good: " + edge.id);
      if (edge.role === "reported_sale") assert(cards.get(edge.via)?.effects?.sale?.some(x => x.good === edge.id && x.saleFraction > 0),
        "price effect not in native card: " + edge.via + " => " + edge.id);
      if (edge.role === "technology_resource") assert(city.get(edge.via)?.localResourceOrOneUnitStock === edge.id,
        "resource not required by this city technology: " + edge.via);
      if (edge.role === "processed_output") assert(recipes.get(edge.via)?.good === edge.id, "wrong recipe output: " + edge.id);
      if (edge.role === "regional_brand") assert(brands.get(edge.id)?.registeredInPortsGoods === true
        && brands.get(edge.id)?.originPort === edge.via, "mistaken regional brand: " + edge.id);
      seenGoods.add(edge.id); count.exactTradeEdges++;
    }

    const factual = { portId: path.portId, year: path.minReviewYear ?? 1720, nativeContextReady: true,
      reported: Object.fromEntries(path.proofs.map(p => [p.card, true])) };
    const before = JSON.stringify(factual);
    function gate(state, expected, reason) {
      assert(evaluateDossierFixture(path, state).status === expected, path.id + ": " + reason);
      count.gateChecks++;
    }
    gate(factual, "ready_without_grant", "all reports");
    gate(factual, "ready_without_grant", "read-only repeat deterministic");
    assert(before === JSON.stringify(factual), "read-only gate mutated player state");
    for (const proof of path.proofs) {
      gate({ ...factual, reported: { ...factual.reported, [proof.card]: false }, discovered: { [proof.card]: true } },
        "missing_reports", "missing requirement / discovery-only: " + proof.card);
    }
    gate({ ...factual, portId: "not_the_required_port" }, "wrong_port", "all proofs cannot bypass local venue");
    gate({ ...factual, nativeContextReady: false }, "native_context_blocked", "existing conditions still required");
    gate({ ...factual, completed: { [path.id]: true } }, "already_completed", "explicit prior completion not a second grant");
    gate({ ...factual, year: NaN }, "too_early", "invalid year does not pass");
    if (path.minReviewYear) gate({ ...factual, year: path.minReviewYear - 1 }, "too_early", "review before the required era");
  }
  assert(diverse.size === catalog.domains.length, "proofs do not exercise all broad fields");
  return { ...count, coveredDomains: diverse.size, actualGoods: seenGoods.size, distinctTechnologyIds: foundTech.size,
    gameplayChanges: 0, globalPlayerTree: false,
    worldTechnologyUsesCalendarGate: catalog.calendarBlocksWorldTechnology ?? "not_recorded_in_older_export" };
}

if (process.argv[1] && pathToFileURL(process.argv[1]).href === import.meta.url) {
  try {
    const path = process.argv[2];
    assert(path && process.argv.length === 3, "usage: node tools/validate-fusion-research-plan.mjs CROSSWALK_JSON_OR_-");
    const plan = JSON.parse(readFileSync(fileURLToPath(new URL("./fusion-research-implementation.json", import.meta.url)), "utf8"));
    const data = JSON.parse(readFileSync(path === "-" ? 0 : path, "utf8"));
    console.log(JSON.stringify(validatePlan(plan, data)));
  } catch (err) {
    console.error(err instanceof Error ? err.message : err);
    process.exitCode = 1;
  }
}
