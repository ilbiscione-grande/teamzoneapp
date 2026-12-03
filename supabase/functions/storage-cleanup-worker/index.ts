import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2.57.4";
import {
  correlationId,
  sanitizedLog,
  withCorrelation,
} from "../_shared/observability.ts";
import { matchesWorkerToken } from "../_shared/worker_token.ts";
import { groupByBucket, type StorageFile } from "../_shared/storage_cleanup.ts";

// Städjobb för filer (20270513090000_storage_file_cleanup.sql): removes
// contract files and travel receipts whose rows are gone, for example after
// a person was erased. Started every night by pg_cron
// (internal.invoke_storage_cleanup_worker) with the support worker's token,
// only when there is something to remove. The database lists the files;
// only Storage can remove them. File names are never logged.

const jsonHeaders = { "content-type": "application/json" };
const batchSize = 200;
const maxRounds = 10;

Deno.serve(async (request) => {
  const requestId = correlationId(request);
  const respond = (body: unknown, status: number) =>
    withCorrelation(
      new Response(JSON.stringify(body), { status, headers: jsonHeaders }),
      requestId,
    );
  if (request.method !== "POST") {
    return respond({ error: "method_not_allowed" }, 405);
  }
  if (
    !await matchesWorkerToken(
      request,
      Deno.env.get("SUPPORT_WORKER_TOKEN") ?? "",
    )
  ) {
    return respond({ error: "unauthorized" }, 401);
  }
  const url = Deno.env.get("SUPABASE_URL");
  const secretKeys = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") ?? "{}");
  const secret = secretKeys.default ??
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !secret) return respond({ error: "worker_not_configured" }, 503);

  const client = createClient(url, secret, { auth: { persistSession: false } });
  let found = 0;
  let removed = 0;
  let failed = 0;
  // Each round lists what is left; a round that removes nothing ends it, so
  // a file Storage keeps refusing is not tried over and over.
  for (let round = 0; round < maxRounds; round++) {
    const { data, error } = await client.schema("api").rpc(
      "orphan_storage_files",
      { batch_size: batchSize },
    );
    if (error) {
      sanitizedLog("worker.failed", "error", requestId, {
        component: "storage_cleanup",
        operation: "list",
        error_type: error.code ?? "database",
      });
      return respond({ error: "list_failed", found, removed }, 500);
    }
    const files = (data ?? []) as StorageFile[];
    found += files.length;
    let removedThisRound = 0;
    for (const [bucket, names] of groupByBucket(files)) {
      const { data: gone, error: removeError } = await client.storage
        .from(bucket).remove(names);
      if (removeError) {
        failed += names.length;
        sanitizedLog("worker.failed", "warning", requestId, {
          component: "storage_cleanup",
          operation: "remove",
          error_type: removeError.name ?? "storage",
        });
        continue;
      }
      removedThisRound += gone?.length ?? 0;
    }
    removed += removedThisRound;
    if (files.length < batchSize || removedThisRound === 0) break;
  }
  sanitizedLog("worker.completed", "info", requestId, {
    component: "storage_cleanup",
    result: "completed",
  });
  return respond({ found, removed, failed }, 200);
});
