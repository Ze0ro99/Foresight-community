import test from "node:test";
import assert from "node:assert/strict";
import { translationQuote, translatedMessage, equalSharePreview, COMMUNITY_POLICY } from "../lib/domain.mjs";
import { getPiApiBase } from "../lib/portal-contract.mjs";

test("translation add-on quote is separate and limited to 1-1000 days", () => {
  assert.equal(translationQuote(1).totalPricePi,"0.000001");
  assert.equal(translationQuote(1000).totalPricePi,"0.001000");
  assert.equal(translationQuote(0),null);
  assert.equal(translationQuote(1001),null);
  assert.equal(translationQuote(30).separateFromPremium,true);
  assert.equal(translationQuote(30).paymentExecutionEnabled,false);
});
test("translation preserves original and requires consent", () => {
  assert.equal(translatedMessage("hello","hola","es",false),null);
  const result = translatedMessage("hello","hola","es",true);
  assert.equal(result.original,"hello");
  assert.equal(result.translated,"hola");
  assert.equal(result.originalPreserved,true);
});
test("equal team share preview is exact and does not pay anyone", () => {
  const result = equalSharePreview("100",3);
  assert.equal(result.shareMinorUnits,"33");
  assert.equal(result.remainderMinorUnits,"1");
  assert.equal(result.payoutExecutionEnabled,false);
});
test("community public features are gated until moderation and billing readiness", () => {
  assert.equal(COMMUNITY_POLICY.publicChatEnabled,false);
  assert.equal(COMMUNITY_POLICY.translationPaymentsEnabled,false);
  assert.equal(COMMUNITY_POLICY.teamRevenuePayoutsEnabled,false);
});
test("selected Pi network does not cross-fallback", () => {
  assert.equal(getPiApiBase("mainnet",{PI_TESTNET_API_BASE_URL:"https://test"}),null);
  assert.equal(getPiApiBase("testnet",{PI_TESTNET_API_BASE_URL:"https://test"}),"https://test");
});
