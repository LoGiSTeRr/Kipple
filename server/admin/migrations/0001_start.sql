-- One row per visit (a new one after 30 quiet minutes). `visitor` is a number that only holds for one day (count.js).
CREATE TABLE visits (
  id INTEGER PRIMARY KEY,
  visitor TEXT NOT NULL,
  start INTEGER NOT NULL,          -- milliseconds, like every time here
  last INTEGER NOT NULL,
  hits INTEGER NOT NULL DEFAULT 1,
  seconds INTEGER NOT NULL DEFAULT 0,
  entry TEXT NOT NULL DEFAULT '',
  source TEXT NOT NULL DEFAULT '', -- the site they came from, or utm_source
  medium TEXT NOT NULL DEFAULT '',
  campaign TEXT NOT NULL DEFAULT '',
  term TEXT NOT NULL DEFAULT '',
  country TEXT NOT NULL DEFAULT '',
  region TEXT NOT NULL DEFAULT '',
  city TEXT NOT NULL DEFAULT '',
  browser TEXT NOT NULL DEFAULT '',
  os TEXT NOT NULL DEFAULT '',
  device TEXT NOT NULL DEFAULT ''
);
CREATE INDEX visits_visitor ON visits (visitor, last);
CREATE INDEX visits_start ON visits (start);

CREATE TABLE events (
  id INTEGER PRIMARY KEY,
  visit INTEGER NOT NULL,
  at INTEGER NOT NULL,
  kind TEXT NOT NULL,              -- view, demo, download, buy, paid, exit
  detail TEXT NOT NULL DEFAULT ''  -- the page, or for exit the site
);
CREATE INDEX events_visit ON events (visit);

-- The day's secret for the visitor numbers. Deleted the next day: after that nobody can tie a number to an address.
CREATE TABLE salts (day TEXT PRIMARY KEY, salt TEXT NOT NULL);

-- Sign-in links and signed-in browsers, as SHA-256 of their token.
CREATE TABLE logins (token TEXT PRIMARY KEY, kind TEXT NOT NULL, created INTEGER NOT NULL, expires INTEGER NOT NULL);
