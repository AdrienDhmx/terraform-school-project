// Load test (same tool as Script-2 of cloud9-scripts.yml) with pass/fail thresholds.
// Usage: node ci/load-test.mjs <url>
// Tunable with env vars: RPS, CONCURRENCY, DURATION_S, MAX_ERROR_RATE, MAX_P95_MS
import { loadTest } from 'loadtest';

const url = process.argv[2];
if (!url) { console.error('usage: node ci/load-test.mjs <url>'); process.exit(2); }

const rps = Number(process.env.RPS ?? 200);
const concurrency = Number(process.env.CONCURRENCY ?? 20);
const maxSeconds = Number(process.env.DURATION_S ?? 60);
const maxErrorRate = Number(process.env.MAX_ERROR_RATE ?? 0.01); // 1 %
const maxP95 = Number(process.env.MAX_P95_MS ?? 500);

console.log(`Load test ${url}: ${rps} req/s, ${concurrency} clients, ${maxSeconds} s`);
const r = await loadTest({ url, requestsPerSecond: rps, concurrency, maxSeconds, agentKeepAlive: true, quiet: true });

const errorRate = r.totalRequests ? r.totalErrors / r.totalRequests : 1;
const p95 = r.percentiles['95'];
console.log(`requests=${r.totalRequests} errors=${r.totalErrors} (${(errorRate * 100).toFixed(2)} %) ` +
  `rps=${r.effectiveRps} mean=${r.meanLatencyMs} ms p50=${r.percentiles['50']} ms p95=${p95} ms p99=${r.percentiles['99']} ms`);

let ok = true;
if (errorRate > maxErrorRate) { console.error(`FAIL error rate > ${maxErrorRate * 100} %`); ok = false; }
if (p95 > maxP95) { console.error(`FAIL p95 latency > ${maxP95} ms`); ok = false; }
if (r.totalRequests < rps * maxSeconds * 0.9) { console.error('FAIL target rate not reached'); ok = false; }
console.log(ok ? 'Load test passed.' : 'Load test failed.');
process.exit(ok ? 0 : 1);
