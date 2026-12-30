import { mkdirSync, writeFileSync } from "node:fs";
import { Agent, request } from "node:https";
import { dirname } from "node:path";
import { performance } from "node:perf_hooks";
import { setTimeout as delay } from "node:timers/promises";
import { parseArgs } from "node:util";

const ticketCount = 100;
const buyersPerTicket = 5;
const requestCount = ticketCount * buyersPerTicket;
const timeoutMs = 30_000;
const pacedMaxInFlight = 2;
const pacedFailureLimit = 5;

const { values } = parseArgs({
  options: {
    "base-url": { type: "string" },
    "event-id": { type: "string" },
    "run-id": { type: "string" },
    out: { type: "string" },
    "pace-rps": { type: "string" },
    execute: { type: "boolean" },
    help: { type: "boolean" },
  },
});

if (values.help) {
  console.log("node tests/week-4/tc09-load.mjs --base-url URL --event-id ID --run-id ID --out PATH [--execute] [--pace-rps 1|2]");
  console.log("Set TC09_API_ID to the approved Learner Lab API ID. Omit --pace-rps for the 500-request burst.");
  process.exit(0);
}

const apiId = process.env.TC09_API_ID ?? "";
if (!/^[a-z0-9]+$/.test(apiId)) {
  throw new Error("Set TC09_API_ID to the approved Learner Lab API ID.");
}
const labHost = apiId + ".execute-api.us-east-1.amazonaws.com";
const pace = values["pace-rps"];
if (pace !== undefined && !/^[12]$/.test(pace)) {
  throw new Error("--pace-rps must be 1 or 2 starts per second.");
}
const rate = pace === undefined ? null : Number(pace);
const clientConcurrency = rate === null ? requestCount : pacedMaxInFlight;

const { "event-id": eventId, "run-id": runId, out, execute = false } = values;
if (!/^show-tc09(?:-[a-z0-9-]{1,48})?$/.test(eventId ?? "")) {
  throw new Error("Use the dedicated TC09 event: show-tc09 or show-tc09-<suffix>.");
}
if (!/^[a-z0-9][a-z0-9-]{0,47}$/.test(runId ?? "") || !out) {
  throw new Error("Provide --run-id (lowercase letters, digits, hyphens) and --out.");
}
const baseUrl = new URL(values["base-url"] ?? "");
if (baseUrl.origin !== `https://${labHost}` || !/^\/[a-zA-Z0-9_-]+\/?$/.test(baseUrl.pathname)
    || baseUrl.username || baseUrl.password || baseUrl.search || baseUrl.hash) {
  throw new Error("Use the approved Learner Lab API host and an explicit stage path.");
}
const url = new URL(`${baseUrl.pathname.replace(/\/$/, "")}/purchases`, baseUrl);

// Interleave tickets so the first 100 requests cover all ticket IDs.
const plan = Array.from({ length: requestCount }, (_, index) => {
  const ticketId = `T-${String(index % ticketCount + 1).padStart(3, "0")}`;
  const buyer = Math.floor(index / ticketCount) + 1;
  return {
    eventId,
    ticketId,
    buyerId: `tc09-${runId}-${ticketId}-${buyer}`,
    idempotencyKey: `tc09:${eventId}:${runId}:${ticketId}:${buyer}`,
  };
});
const metadata = {
  runId, eventId, endpoint: url.href, ticketCount, buyersPerTicket, requestCount,
  loadProfile: rate === null ? "burst" : "paced",
  clientConcurrency,
  rateLimitPerSecond: rate,
};

function startRequest(attempt, agent, runStart) {
  const { eventId, ticketId, buyerId, idempotencyKey } = attempt;
  const payload = JSON.stringify({ eventId, ticketId, buyerId });
  const started = performance.now();
  const startedAt = new Date().toISOString();
  return new Promise((resolve) => {
    let socketAtMs = null;
    const finish = (fields) => resolve({
      ...attempt, startedAt, dispatchOffsetMs: started - runStart, socketAtMs,
      latencyMs: performance.now() - started, ...fields,
    });
    const req = request(url, {
      method: "POST",
      agent,
      signal: AbortSignal.timeout(timeoutMs),
      headers: {
        "Content-Type": "application/json",
        "Content-Length": Buffer.byteLength(payload),
        "Idempotency-Key": idempotencyKey,
      },
    }, (res) => {
      let body = "";
      res.setEncoding("utf8");
      res.on("data", (chunk) => {
        body += chunk;
        if (body.length > 64_000) req.destroy(new Error("Response exceeds evidence size limit"));
      });
      res.on("error", (error) => finish({ status: res.statusCode, transportError: error.message }));
      res.on("end", () => {
        let data;
        try { data = JSON.parse(body); } catch { data = null; }
        finish({
          status: res.statusCode,
          apiRequestId: res.headers["x-amzn-requestid"] ?? res.headers["apigw-requestid"] ?? null,
          orderId: typeof data?.orderId === "string" ? data.orderId : null,
          orderStatus: data?.status ?? null,
          apiError: data?.error ?? null,
        });
      });
    });
    req.on("socket", () => { socketAtMs = performance.now() - runStart; });
    req.on("error", (error) => finish({
      status: null,
      transportError: req.signal?.aborted || error.name === "AbortError" ? "TIMEOUT" : error.message,
    }));
    req.end(payload);
  });
}

async function runPaced(agent, runStart) {
  const active = new Set();
  const results = [];
  let consecutiveFailures = 0;
  let stopReason = null;
  let nextStart = runStart;

  for (const [index, attempt] of plan.entries()) {
    if (active.size >= clientConcurrency) {
      await Promise.race(active);
    }

    while (stopReason === null && performance.now() < nextStart) {
      await delay(Math.ceil(nextStart - performance.now()));
    }
    if (stopReason !== null) {
      break;
    }

    const pending = startRequest(attempt, agent, runStart).then((result) => {
      results[index] = result;
      const failed = result.transportError || result.status === 429 || result.status >= 500;
      consecutiveFailures = failed ? consecutiveFailures + 1 : 0;
      if (consecutiveFailures >= pacedFailureLimit) {
        stopReason = "Five consecutive overload or transport failures";
      }
      active.delete(pending);
    });
    active.add(pending);
    nextStart = performance.now() + 1_000 / rate;
  }

  await Promise.all(active);
  return { results, stopReason };
}

function percentiles(results) {
  const sorted = results.map((r) => r.latencyMs).sort((a, b) => a - b);
  const percentile = (p) => sorted.length
    ? Number(sorted[Math.ceil(p * sorted.length) - 1].toFixed(2))
    : null;
  return { p50: percentile(0.50), p95: percentile(0.95), p99: percentile(0.99) };
}

mkdirSync(dirname(out), { recursive: true });
// Reserve the output before sending traffic. A repeat must use a fresh event and output path.
writeFileSync(out, JSON.stringify({ ...metadata, mode: execute ? "started" : "plan", plan }, null, 2), { flag: "wx" });
if (!execute) {
  console.log(`Plan saved to ${out}. ${requestCount} requests, zero HTTP calls.`);
} else {
  const agent = new Agent({ keepAlive: rate !== null, maxSockets: clientConcurrency });
  const startedAt = new Date().toISOString();
  const start = performance.now();
  const { results, stopReason } = rate === null
    ? { results: await Promise.all(plan.map((attempt) => startRequest(attempt, agent, start))), stopReason: null }
    : await runPaced(agent, start);
  agent.destroy();
  const socketOffsets = results.map((r) => r.socketAtMs).filter((v) => v !== null);
  const http = results.filter((r) => Number.isInteger(r.status));
  const accepted = results.filter((r) => r.status === 202 && !r.transportError);
  const summary = {
    http202: http.filter((r) => r.status === 202).length,
    http429: http.filter((r) => r.status === 429).length,
    http5xx: http.filter((r) => r.status >= 500 && r.status <= 599).length,
    otherHttp: http.filter((r) => ![202, 429].includes(r.status) && !(r.status >= 500 && r.status <= 599)).length,
    noHttpStatus: results.length - http.length,
    transportErrors: results.filter((r) => r.transportError).length,
    timeouts: results.filter((r) => r.transportError === "TIMEOUT").length,
    acceptedWithOrderId: accepted.filter((r) => r.orderId && r.orderStatus === "PENDING").length,
    dispatchSpreadMs: Number((results.at(-1).dispatchOffsetMs - results[0].dispatchOffsetMs).toFixed(2)),
    socketsAssigned: socketOffsets.length,
    socketAssignmentSpreadMs: socketOffsets.length
      ? Number((Math.max(...socketOffsets) - Math.min(...socketOffsets)).toFixed(2))
      : null,
    latencyMs: { all: percentiles(results), http202: percentiles(accepted) },
  };
  writeFileSync(out, JSON.stringify({
    ...metadata, mode: results.length === requestCount ? "executed" : "partial",
    startedAt, endedAt: new Date().toISOString(), attemptsSent: results.length, stopReason,
    timeoutMs, summary, results,
  }, null, 2));
  console.log(JSON.stringify({ attemptsSent: results.length, stopReason, ...summary }, null, 2));
  console.log(`Raw results: ${out}`);
  if (summary.acceptedWithOrderId !== requestCount) process.exitCode = 2;
}
