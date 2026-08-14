import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdtempSync, writeFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { execFileSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import { validateActivity } from "./validate-activities.mjs";

const cliPath = fileURLToPath(new URL("./validate-activities.mjs", import.meta.url));

const valid = {
  id: "tel.akshara.ka.trace",
  level: 2,
  skill: "akshara-recognition",
  audio: "te/akshara_ka_trace.ogg",
  teenScript: "పిల్లలందరూ కలిసి 'క' అని చెప్పండి.",
  visual: "img/akshara_ka.webp",
  durationMin: 4,
  successCriteria: "3 of 4 correct",
};

test("accepts a well-formed activity", () => {
  assert.deepEqual(validateActivity(valid), []);
});

test("rejects a missing required field", () => {
  const { teenScript, ...rest } = valid;
  const errors = validateActivity(rest);
  assert.ok(errors.some((e) => e.includes("teenScript")));
});

test("rejects an id that does not match the dotted-lowercase convention", () => {
  const errors = validateActivity({ ...valid, id: "Tel Akshara KA" });
  assert.ok(errors.some((e) => e.includes("id")));
});

test("rejects a duration outside 1 to 20 minutes", () => {
  assert.ok(validateActivity({ ...valid, durationMin: 0 }).length > 0);
  assert.ok(validateActivity({ ...valid, durationMin: 21 }).length > 0);
});

test("rejects an unknown property", () => {
  const errors = validateActivity({ ...valid, forChildren: ["c_1"] });
  assert.ok(errors.some((e) => e.includes("forChildren")));
});

test("rejects an audio path outside the language pack", () => {
  const errors = validateActivity({ ...valid, audio: "en/hello.ogg" });
  assert.ok(errors.some((e) => e.includes("audio")));
});

function runCli(dir) {
  try {
    const stdout = execFileSync("node", [cliPath, dir], { encoding: "utf8" });
    return { code: 0, stdout, stderr: "" };
  } catch (err) {
    return { code: err.status, stdout: err.stdout ?? "", stderr: err.stderr ?? "" };
  }
}

test("rejects two files declaring the same id", () => {
  const dir = mkdtempSync(join(tmpdir(), "kalam-dup-"));
  try {
    const a = { ...valid, id: "tel.akshara.ka.trace" };
    const b = { ...valid, id: "tel.akshara.ka.trace" };
    writeFileSync(join(dir, "tel.akshara.ka.trace.json"), JSON.stringify(a));
    writeFileSync(join(dir, "tel.akshara.ka.trace.dup.json"), JSON.stringify(b));

    const { code, stderr } = runCli(dir);
    assert.equal(code, 1);
    assert.ok(stderr.includes("duplicate id"));
    assert.ok(stderr.includes("tel.akshara.ka.trace"));
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});

test("rejects a file whose name does not match its id", () => {
  const dir = mkdtempSync(join(tmpdir(), "kalam-name-"));
  try {
    writeFileSync(join(dir, "wrong-name.json"), JSON.stringify(valid));

    const { code, stderr } = runCli(dir);
    assert.equal(code, 1);
    assert.ok(stderr.includes("filename must match id"));
    assert.ok(stderr.includes(`${valid.id}.json`));
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});
