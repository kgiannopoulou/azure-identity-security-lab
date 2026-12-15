const test = require("node:test");
const assert = require("node:assert/strict");
const {
  parseScope,
  collectAssignments,
  buildReport,
  redactReport,
} = require("../scripts/audit-rbac.js");

// Made-up data: no real subscription, tenant or account.
const SUBSCRIPTION = "/subscriptions/00000000-0000-0000-0000-000000000001";
const SCOPE = `${SUBSCRIPTION}/resourceGroups/rg-identity-security-lab`;

const assignment = (id, role, overrides = {}) => ({
  id,
  principalId: `oid-${id}`,
  principalName: `group-${id}`,
  principalType: "Group",
  roleDefinitionName: role,
  scope: SCOPE,
  ...overrides,
});

test("parseScope accepts subscription, resource group and resource scopes", () => {
  const vm = `${SCOPE}/providers/Microsoft.Compute/virtualMachines/vm1`;
  for (const scope of [SUBSCRIPTION, SCOPE, vm]) {
    assert.equal(parseScope(scope), scope);
  }
  assert.equal(parseScope(`${SCOPE}/`), SCOPE);
});

test("parseScope undoes the Git Bash path conversion", () => {
  assert.equal(parseScope(`C:/Program Files/Git${SCOPE}`), SCOPE);
});

test("parseScope rejects missing, malformed and unsafe values", () => {
  assert.throws(() => parseScope(undefined), /configure AZURE_SCOPE/);
  assert.throws(() => parseScope("rg-identity-security-lab"), /must look like/);
  assert.throws(() => parseScope("/subscriptions/YOUR_SUBSCRIPTION_ID"), /must look like/);
  for (const suffix of ['" & calc & "', "%PATH%", "$(id)", ";id", "\nid"]) {
    assert.throws(() => parseScope(SCOPE + suffix), /must look like/);
  }
});

test("collectAssignments merges both queries without duplicates or unrelated scopes", () => {
  const inherited = assignment("a", "Owner", { scope: SUBSCRIPTION });
  const direct = assignment("b", "Reader");
  const onResource = assignment("c", "Owner", { scope: `${SCOPE}/providers/x/y/z` });
  const otherGroup = assignment("d", "Owner", { scope: `${SCOPE}-other` });
  const calls = [];
  const fakeAz = (args) => {
    calls.push(args);
    return args.includes("--all")
      ? [inherited, direct, onResource, otherGroup]
      : [inherited, direct];
  };

  const ids = collectAssignments(SCOPE, fakeAz).map((item) => item.id);

  assert.deepEqual(ids, ["a", "b", "c"]);
  // Azure CLI rejects --all combined with --scope.
  assert.ok(calls.every((args) => !(args.includes("--all") && args.includes("--scope"))));
});

test("buildReport flags roles that can grant access, and only those", () => {
  const roles = [
    "Owner",
    "User Access Administrator",
    "Role Based Access Control Administrator",
    "Contributor",
    "Reader",
  ];
  const report = buildReport(roles.map((role, i) => assignment(String(i), role)), SCOPE);
  assert.equal(report.totalAssignments, 5);
  assert.equal(report.itemsRequiringReview, 3);
  assert.deepEqual(
    report.assignments.map((item) => item.status),
    ["REVIEW", "REVIEW", "REVIEW", "OK", "OK"]
  );
});

test("buildReport does not pass an assignment whose role is unknown", () => {
  const [item] = buildReport([assignment("a", null, { principalName: "" })], SCOPE).assignments;
  assert.equal(item.status, "REVIEW");
  assert.equal(item.role, "Unknown");
  assert.equal(item.principal, "oid-a");
});

test("buildReport records where the assignment was made", () => {
  const scopes = [SCOPE.toUpperCase(), SUBSCRIPTION, `${SCOPE}/providers/x/y/z`];
  const report = buildReport(scopes.map((scope, i) => assignment(String(i), "Reader", { scope })), SCOPE);
  assert.deepEqual(
    report.assignments.map((item) => item.scopeLevel),
    ["at scope", "inherited", "below scope"]
  );
});

test("redactReport keeps group names and removes users and IDs", () => {
  const report = buildReport(
    [
      assignment("a", "Reader"),
      assignment("b", "Owner", { principalName: "someone@example.com", principalType: "User" }),
      assignment("c", "Reader", { scope: "/providers/Microsoft.Management/managementGroups/secret-mg" }),
    ],
    SCOPE
  );
  const text = JSON.stringify(redactReport(report));
  assert.match(text, /group-a/);
  assert.match(text, /<User>/);
  assert.doesNotMatch(text, /someone@|00000000-|secret-mg|oid-/);
});
