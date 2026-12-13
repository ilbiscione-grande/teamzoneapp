import assert from "node:assert/strict";
import { test } from "node:test";
import { takeHandoff } from "../lib/session-handoff.ts";

const code = "A".repeat(60) + "_-b9";

test("the code is taken out and the rest of the fragment kept", () => {
  assert.deepEqual(takeHandoff(`#tz_handoff=${code}`), { code, rest: "" });
  assert.deepEqual(takeHandoff(`#tab=2&tz_handoff=${code}`), { code, rest: "#tab=2" });
  assert.deepEqual(takeHandoff("#tab=2"), { code: null, rest: "#tab=2" });
  assert.deepEqual(takeHandoff(""), { code: null, rest: "" });
});

test("a malformed code is removed but never used", () => {
  assert.deepEqual(takeHandoff("#tz_handoff=short"), { code: null, rest: "" });
  assert.deepEqual(takeHandoff("#tz_handoff=<script>alert(1)</script>"), { code: null, rest: "" });
});
