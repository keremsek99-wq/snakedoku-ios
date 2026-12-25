import catalog from "../events.json" with { type: "json" };

/**
 * The allow-list lives in events.json, shared with the app's unit tests.
 * A report that does not match it is dropped, field by field: anything not named
 * here never reaches the database, so a client bug cannot start storing an identifier.
 */
type Rule = { detail?: string[] | string; level?: [number, number] };
type Catalog = { patterns: Record<string, string>; apps: Record<string, Record<string, Rule>> };

const CATALOG = catalog as unknown as Catalog;
const PATTERNS = new Map(Object.entries(CATALOG.patterns).map(([key, source]) => [key, new RegExp(source)]));

export const APPS = Object.keys(CATALOG.apps);
export const ENVS = ["appstore", "testflight", "debug"] as const;

export const MAX_EVENTS = 20;
export const MAX_BODY_BYTES = 8192;
/** A client adds up the same count before sending; one report may carry up to this many. */
export const MAX_N = 1000;

const ENV_SET = new Set<string>(ENVS);
const VERSION = /^[0-9A-Za-z._-]{1,20}$/;
const REGION = /^[A-Z]{2}$/;
const LANG = /^[a-z]{2,3}$/;

export type IngestEvent = {
  app: string;
  name: string;
  version: string;
  region: string;
  lang: string;
  env: string;
  day: string;
  /** 0 when this event has no level (or chapter, or thread length). */
  level: number;
  /** Empty when this event has no detail. */
  detail: string;
  n: number;
};

export type ParseResult = { ok: true; events: IngestEvent[] } | { ok: false };

export function parseBatch(value: unknown): ParseResult {
  if (!isRecord(value) || typeof value.app !== "string" || !(value.app in CATALOG.apps)) return { ok: false };
  if (!Array.isArray(value.events) || value.events.length > MAX_EVENTS) return { ok: false };
  const app = value.app;
  const events: IngestEvent[] = [];
  for (const item of value.events) {
    const parsed = parseEvent(app, item);
    if (parsed) events.push(parsed);
  }
  return { ok: true, events };
}

export function validApp(value: string): boolean {
  return value in CATALOG.apps;
}

export function validEnv(value: string): boolean {
  return ENV_SET.has(value);
}

export function validVersion(value: string): boolean {
  return VERSION.test(value);
}

export function rule(app: string, name: string): Rule | undefined {
  const events = CATALOG.apps[app];
  return events && Object.prototype.hasOwnProperty.call(events, name) ? events[name] : undefined;
}

function parseEvent(app: string, value: unknown): IngestEvent | null {
  if (!isRecord(value)) return null;
  const { name, version, region, lang, env, day } = value;
  if (typeof name !== "string") return null;
  const spec = rule(app, name);
  if (!spec) return null;
  if (typeof version !== "string" || !VERSION.test(version)) return null;
  if (typeof region !== "string" || !REGION.test(region)) return null;
  if (typeof lang !== "string" || !LANG.test(lang)) return null;
  if (typeof env !== "string" || !ENV_SET.has(env)) return null;
  if (typeof day !== "string" || !isDay(day)) return null;

  const level = "level" in value ? value.level : 0;
  if (typeof level !== "number" || !Number.isInteger(level)) return null;
  if (spec.level) {
    if (level < spec.level[0] || level > spec.level[1]) return null;
  } else if (level !== 0) {
    return null;
  }

  const detail = "detail" in value ? value.detail : "";
  if (typeof detail !== "string") return null;
  if (!detailAllowed(spec, detail)) return null;

  const n = "n" in value ? value.n : 1;
  if (typeof n !== "number" || !Number.isInteger(n) || n < 1 || n > MAX_N) return null;

  return { app, name, version, region, lang, env, day, level, detail, n };
}

function detailAllowed(spec: Rule, detail: string): boolean {
  if (spec.detail === undefined) return detail === "";
  if (Array.isArray(spec.detail)) return spec.detail.includes(detail);
  const pattern = PATTERNS.get(spec.detail);
  return pattern !== undefined && pattern.test(detail);
}

export function isDay(value: string): boolean {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(value)) return false;
  const [year, month, day] = value.split("-").map(Number);
  if (year < 2024 || year > 2100) return false;
  const date = new Date(Date.UTC(year, month - 1, day));
  return date.getUTCFullYear() === year && date.getUTCMonth() === month - 1 && date.getUTCDate() === day;
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}
