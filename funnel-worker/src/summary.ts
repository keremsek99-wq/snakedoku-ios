import { isDay, validApp, validEnv, validVersion } from "./validate.ts";

/** Columns a summary may group by. Only these names ever reach the SQL text. */
export const GROUPABLE = ["version", "region", "lang", "env", "day", "level", "detail"] as const;
const GROUP_SET = new Set<string>(GROUPABLE);
export const MAX_ROWS = 5000;

export type SummaryQuery =
  | { ok: true; sql: string; params: (string | number)[]; group: string[] }
  | { ok: false };

/**
 * GET /summary?app=purl[&env=appstore][&version=1.5.2][&from=YYYY-MM-DD][&to=YYYY-MM-DD]
 *   [&name=level_done][&by=level,detail,env]
 * Sums n per name and the chosen columns (default: level, detail, env).
 */
export function summaryQuery(params: URLSearchParams): SummaryQuery {
  const app = params.get("app") ?? "";
  const env = params.get("env") ?? "";
  const version = params.get("version") ?? "";
  const from = params.get("from") ?? "";
  const to = params.get("to") ?? "";
  const name = params.get("name") ?? "";
  if (!validApp(app)) return { ok: false };
  if (env !== "" && !validEnv(env)) return { ok: false };
  if (version !== "" && !validVersion(version)) return { ok: false };
  if ((from !== "" && !isDay(from)) || (to !== "" && !isDay(to))) return { ok: false };
  if (name !== "" && !/^[a-z][a-z0-9_]{0,31}$/.test(name)) return { ok: false };

  const requested = (params.get("by") ?? "level,detail,env").split(",").map((item) => item.trim()).filter(Boolean);
  if (requested.some((item) => !GROUP_SET.has(item))) return { ok: false };
  const group = ["name", ...GROUPABLE.filter((column) => requested.includes(column))];

  const columns = group.join(", ");
  const sql = `SELECT ${columns}, SUM(n) AS n FROM counts
WHERE app = ? AND (? = '' OR env = ?) AND (? = '' OR version = ?)
  AND (? = '' OR day >= ?) AND (? = '' OR day <= ?) AND (? = '' OR name = ?)
GROUP BY ${columns}
ORDER BY ${columns}
LIMIT ${MAX_ROWS}`;
  return { ok: true, sql, params: [app, env, env, version, version, from, from, to, to, name, name], group };
}
