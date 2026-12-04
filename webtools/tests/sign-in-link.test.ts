import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { linkFailed } from "../lib/account.ts";

test("an expired or used confirmation link is not taken as confirmed", () => {
  assert.equal(linkFailed("?konto=bekraftat&error=access_denied&error_code=otp_expired", ""), true);
  assert.equal(linkFailed("?konto=bekraftat", "#error=access_denied&error_code=otp_expired&error_description=Email+link+is+invalid"), true);
  assert.equal(linkFailed("?konto=bekraftat", ""), false);
  assert.equal(linkFailed("?konto=bekraftat&code=abc", ""), false);
  assert.equal(linkFailed("", ""), false);
});

test("the sign-in page shows the confirmation only without an error, and the failure has English text", () => {
  const page = readFileSync(new URL("../components/sign-in.tsx", import.meta.url), "utf8");
  assert.match(page, /konto"\) === "bekraftat" && !failedLink/);
  const english = readFileSync(new URL("../lib/i18n/en/account.ts", import.meta.url), "utf8");
  assert.match(english, /"Bekräftelselänken gick inte att använda\./);
});
