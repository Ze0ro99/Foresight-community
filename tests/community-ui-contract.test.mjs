import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const component = readFileSync(new URL("../components/CommunityWorkspace.tsx", import.meta.url), "utf8");
const page = readFileSync(new URL("../app/page.tsx", import.meta.url), "utf8");
const css = readFileSync(new URL("../app/globals.css", import.meta.url), "utf8");

test("community preview is explicitly marked as illustrative and not live", () => {
  assert.match(component, /PREVIEW WORKSPACE/);
  assert.match(component, /No live community account or database is connected/);
  assert.match(component, /Sending is disabled until identity and access controls are integrated/);
});

test("room navigation and search are locally interactive", () => {
  assert.match(component, /useState<Room|useState\(rooms\[0\]\.id\)/);
  assert.match(component, /setActiveRoomId/);
  assert.match(component, /setQuery/);
  assert.match(component, /filteredRooms/);
});

test("Arabic and English layouts use explicit direction and switchable locale", () => {
  assert.match(component, /setLocale/);
  assert.match(component, /dir=\{isArabic \? "rtl" : "ltr"\}/);
  assert.match(component, /lang=\{locale\}/);
  assert.match(component, /التبديل إلى العربية/);
});

test("message sending and reporting are gated while identity is unavailable", () => {
  assert.match(component, /disabled aria-label=\{t\.signIn\}/);
  assert.match(component, /reportDisabled/);
  assert.match(component, /Pi identity is not connected/);
});

test("the demo shell does not call APIs or connect to a database", () => {
  assert.doesNotMatch(component, /fetch\s*\(|createClient|supabase-js|createPayment/);
  assert.match(page, /CommunityWorkspace/);
  assert.match(css, /\.community-layout/);
  assert.match(css, /@media\(max-width:700px\)/);
});
