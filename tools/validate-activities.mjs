#!/usr/bin/env node
import { readFileSync, readdirSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import Ajv2020 from "ajv/dist/2020.js";

const here = dirname(fileURLToPath(import.meta.url));
const schema = JSON.parse(readFileSync(join(here, "activity-schema.json"), "utf8"));

const ajv = new Ajv2020({ allErrors: true, strict: false });
const compiled = ajv.compile(schema);

/**
 * Validate one activity object.
 * @returns {string[]} human-readable errors; empty array means valid.
 */
export function validateActivity(activity) {
  if (compiled(activity)) return [];
  return compiled.errors.map((e) => {
    const where = e.instancePath || e.params?.missingProperty || e.params?.additionalProperty || "(root)";
    return `${where} ${e.message}`;
  });
}

function main() {
  const dir = process.argv[2];
  if (!dir) {
    console.error("usage: validate-activities.mjs <directory>");
    process.exit(1);
  }

  let files;
  try {
    files = readdirSync(dir).filter((f) => f.endsWith(".json"));
  } catch {
    console.error(`error: cannot read directory ${dir}`);
    process.exit(1);
  }

  const seenIds = new Map();
  let failures = 0;

  for (const file of files) {
    const path = join(dir, file);
    let parsed;
    try {
      parsed = JSON.parse(readFileSync(path, "utf8"));
    } catch (err) {
      console.error(`${path}: invalid JSON - ${err.message}`);
      failures++;
      continue;
    }

    for (const message of validateActivity(parsed)) {
      console.error(`${path}: ${message}`);
      failures++;
    }

    if (parsed?.id) {
      if (seenIds.has(parsed.id)) {
        console.error(`${path}: duplicate id '${parsed.id}', already used by ${seenIds.get(parsed.id)}`);
        failures++;
      } else {
        seenIds.set(parsed.id, path);
      }
    }

    const expected = `${parsed?.id}.json`;
    if (parsed?.id && file !== expected) {
      console.error(`${path}: filename must match id (expected ${expected})`);
      failures++;
    }
  }

  if (failures > 0) {
    console.error(`\n${failures} problem(s) in ${files.length} file(s)`);
    process.exit(1);
  }
  console.log(`${files.length} activity file(s) valid`);
}

if (process.argv[1] === fileURLToPath(import.meta.url)) main();
