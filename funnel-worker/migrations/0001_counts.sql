-- One row per coarse bucket. n is how many reports landed in that bucket.
-- level 0 and detail '' mean the event does not use that dimension.
CREATE TABLE IF NOT EXISTS counts (
  app TEXT NOT NULL,
  name TEXT NOT NULL,
  version TEXT NOT NULL,
  region TEXT NOT NULL,
  lang TEXT NOT NULL,
  env TEXT NOT NULL,
  day TEXT NOT NULL,
  level INTEGER NOT NULL DEFAULT 0,
  detail TEXT NOT NULL DEFAULT '',
  n INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (app, name, version, region, lang, env, day, level, detail)
);
