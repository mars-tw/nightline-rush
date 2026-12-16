CREATE TABLE IF NOT EXISTS profiles (
 id TEXT PRIMARY KEY, rev INTEGER NOT NULL, content TEXT NOT NULL, rating INTEGER NOT NULL DEFAULT 1000
);
CREATE INDEX IF NOT EXISTS ranking ON profiles(rating DESC);
CREATE TABLE IF NOT EXISTS auth_replays (proof TEXT PRIMARY KEY, expires INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS ad_receipts (tx TEXT PRIMARY KEY, intent TEXT UNIQUE NOT NULL, expires INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS room_budget (period TEXT PRIMARY KEY, used INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS reports (id TEXT PRIMARY KEY, player TEXT NOT NULL, created INTEGER NOT NULL, unit TEXT NOT NULL);

CREATE INDEX IF NOT EXISTS seasonal_times ON profiles(json_extract(content,'$.season.id'),json_extract(content,'$.season.cup')) WHERE json_extract(content,'$.season.cup') IS NOT NULL;
CREATE TABLE IF NOT EXISTS checks(name TEXT PRIMARY KEY, checked INTEGER NOT NULL, detail TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS trial_pass(digest TEXT PRIMARY KEY, expires INTEGER NOT NULL);
