#!/usr/bin/env node
/**
 * CloudSecure Ltd. - Azure RBAC security auditor (Phase 6)
 *
 * Reads the role assignments that affect AZURE_SCOPE through the signed-in
 * Azure CLI session and marks the ones that need a manual review. Read only.
 *
 * Usage:
 *   az login
 *   export AZURE_SCOPE="/subscriptions/<id>/resourceGroups/rg-identity-security-lab"
 *   npm run audit:rbac
 *
 * Writes:
 *   reports/rbac-audit.json            full report (git-ignored)
 *   reports/rbac-audit.redacted.json   subscription ID and user names removed
 */
const { execFileSync, execSync } = require("node:child_process");
const fs = require("node:fs");
const path = require("node:path");

const REPORTS_DIR = path.join(__dirname, "..", "reports");

// Roles that can grant access to others, so their holders can escalate privileges.
const PRIVILEGED_ROLES = [
  "Owner",
  "User Access Administrator",
  "Role Based Access Control Administrator",
];

const SCOPE_PATTERN =
  /^\/subscriptions\/[0-9a-f-]{36}(\/resourceGroups\/[\w.()-]+(\/providers\/[\w.()/-]+)?)?$/i;

/**
 * Validates the scope. The strict pattern also keeps shell metacharacters out
 * of the command line that Windows needs (see runAz).
 */
function parseScope(value) {
  if (!value) {
    throw new Error("Please configure AZURE_SCOPE.");
  }
  // Git Bash on Windows rewrites "/subscriptions/..." to "C:/Program Files/Git/subscriptions/...".
  const scope = value
    .trim()
    .replace(/^[a-z]:\/.*?(?=\/subscriptions\/)/i, "")
    .replace(/\/+$/, "");
  if (!SCOPE_PATTERN.test(scope)) {
    throw new Error(
      "AZURE_SCOPE must look like /subscriptions/<subscription-id>/resourceGroups/<name>."
    );
  }
  return scope;
}

function runAz(args) {
  const options = {
    encoding: "utf8",
    maxBuffer: 64 * 1024 * 1024,
    stdio: ["ignore", "pipe", "pipe"],
  };
  try {
    // On Windows the CLI is az.cmd, which Node can only start through a shell.
    const output =
      process.platform === "win32"
        ? execSync(["az", ...args.map((arg) => `"${arg}"`)].join(" "), options)
        : execFileSync("az", args, options);
    return JSON.parse(output);
  } catch (error) {
    if (error.code === "ENOENT") {
      throw new Error("Azure CLI (az) not found. Install it and run 'az login'.");
    }
    throw new Error(String(error.stderr || "").trim() || error.message);
  }
}

/**
 * Azure CLI does not accept --scope together with --all, so two queries are merged:
 * one for assignments at and above the scope, one for assignments below it.
 */
function collectAssignments(scope, az = runAz) {
  const common = [
    "--fill-principal-name", "true",
    "--fill-role-definition-name", "true",
    "--output", "json",
  ];
  const atOrAbove = az([
    "role", "assignment", "list",
    "--scope", scope,
    "--include-inherited",
    ...common,
  ]);
  const subscriptionId = scope.split("/")[2];
  const below = az([
    "role", "assignment", "list",
    "--all",
    "--subscription", subscriptionId,
    ...common,
  ]).filter((item) => item.scope.toLowerCase().startsWith(`${scope.toLowerCase()}/`));

  const unique = new Map();
  for (const item of [...atOrAbove, ...below]) {
    unique.set(item.id.toLowerCase(), item);
  }
  return [...unique.values()];
}

function scopeLevel(assignmentScope, auditedScope) {
  const assigned = assignmentScope.toLowerCase();
  const audited = auditedScope.toLowerCase();
  if (assigned === audited) return "at scope";
  return assigned.startsWith(`${audited}/`) ? "below scope" : "inherited";
}

function classify(role) {
  if (!role) {
    return { status: "REVIEW", reason: "Role name could not be resolved" };
  }
  if (PRIVILEGED_ROLES.includes(role)) {
    return { status: "REVIEW", reason: "Role can grant access to others" };
  }
  return { status: "OK", reason: null };
}

function buildReport(assignments, scope, now = new Date()) {
  const items = assignments.map((item) => ({
    principal: item.principalName || item.principalId,
    principalType: item.principalType || "Unknown",
    role: item.roleDefinitionName || "Unknown",
    scope: item.scope,
    scopeLevel: scopeLevel(item.scope, scope),
    ...classify(item.roleDefinitionName),
  }));
  return {
    auditDate: now.toISOString(),
    auditedScope: scope,
    totalAssignments: items.length,
    itemsRequiringReview: items.filter((item) => item.status === "REVIEW").length,
    assignments: items,
  };
}

/** Copy of the report that is safe to commit: only group names are kept. */
function redactReport(report) {
  const maskScope = (scope) =>
    scope
      .replace(/(\/subscriptions\/)[^/]+/i, "$1<subscription-id>")
      .replace(/(\/managementGroups\/)[^/]+/i, "$1<management-group>");
  return {
    ...report,
    auditedScope: maskScope(report.auditedScope),
    assignments: report.assignments.map((item) => ({
      ...item,
      principal: item.principalType === "Group" ? item.principal : `<${item.principalType}>`,
      scope: maskScope(item.scope),
    })),
  };
}

function main() {
  try {
    const scope = parseScope(process.env.AZURE_SCOPE);
    console.log("Starting Azure RBAC audit...\n");

    const report = buildReport(collectAssignments(scope), scope);

    fs.mkdirSync(REPORTS_DIR, { recursive: true });
    const save = (name, data) => {
      const file = path.join(REPORTS_DIR, name);
      fs.writeFileSync(file, `${JSON.stringify(data, null, 2)}\n`);
      return path.relative(process.cwd(), file);
    };
    const saved = save("rbac-audit.json", report);
    const redacted = save("rbac-audit.redacted.json", redactReport(report));

    console.log("Audit completed!");
    console.log("Total assignments:", report.totalAssignments);
    console.log("Items requiring review:", report.itemsRequiringReview);
    for (const item of report.assignments.filter(({ status }) => status === "REVIEW")) {
      console.log(`  REVIEW  ${item.principal} - ${item.role} (${item.scopeLevel}): ${item.reason}`);
    }
    console.log("Report saved:", saved);
    console.log("Redacted copy:", redacted);
  } catch (error) {
    console.error("RBAC audit failed:", error.message);
    process.exitCode = 1;
  }
}

if (require.main === module) {
  main();
}

module.exports = { parseScope, collectAssignments, buildReport, redactReport };
