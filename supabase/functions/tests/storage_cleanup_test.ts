import { assertEquals } from "jsr:@std/assert@1.0.14";
import { groupByBucket } from "../_shared/storage_cleanup.ts";
import { matchesWorkerToken } from "../_shared/worker_token.ts";

Deno.test("groups files per cleanup bucket and ignores others", () => {
  const groups = groupByBucket([
    { bucket_id: "contract-files", name: "club/a.pdf" },
    { bucket_id: "travel-receipts", name: "club/r.jpg" },
    { bucket_id: "contract-files", name: "club/b.pdf" },
    { bucket_id: "contract-files", name: "club/a.pdf" },
    { bucket_id: "activity-files", name: "club/x.pdf" },
    { bucket_id: "contract-files", name: "../escape" },
    { bucket_id: "contract-files", name: "" },
  ]);
  assertEquals([...groups.entries()], [
    ["contract-files", ["club/a.pdf", "club/b.pdf"]],
    ["travel-receipts", ["club/r.jpg"]],
  ]);
});

Deno.test("worker token must match exactly", async () => {
  const request = (token?: string) =>
    new Request("http://x", {
      method: "POST",
      headers: token ? { "x-teamzone-worker-token": token } : {},
    });
  assertEquals(await matchesWorkerToken(request("secret"), "secret"), true);
  assertEquals(await matchesWorkerToken(request("secreT"), "secret"), false);
  assertEquals(await matchesWorkerToken(request(), "secret"), false);
  assertEquals(await matchesWorkerToken(request("secret"), ""), false);
});
