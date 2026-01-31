-- Peninsula Date Night CLI Database Schema
-- SQLite database for storing venues, favorites, history, and configuration

-- Venues discovered from scraping and manual curation
CREATE TABLE IF NOT EXISTS venues (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL,
    type TEXT NOT NULL,  -- 'dining', 'activity', 'live_music', 'cooking_class', etc.
    category TEXT,  -- 'italian', 'brewery', 'escape_room', etc.
    price_level INTEGER,  -- 1=$ (0-25), 2=$$ (25-50), 3=$$$ (50-100), 4=$$$$ (100+)
    description TEXT,
    address TEXT,
    city TEXT NOT NULL,
    zip_code TEXT,
    latitude REAL,  -- From geocoding
    longitude REAL,
    url TEXT UNIQUE NOT NULL,  -- Source blog post URL or social media URL
    source_name TEXT,  -- 'paloaltoonline', 'youtube:feedmeimei', 'instagram:bayareafoodie', etc.
    date_discovered TEXT DEFAULT (datetime('now')),  -- ISO 8601 format
    last_updated TEXT DEFAULT (datetime('now')),
    is_active INTEGER DEFAULT 1,  -- 0 if venue closed or unavailable
    aggregate_rating REAL,  -- Average of user ratings (1-5)
    visit_count INTEGER DEFAULT 0
);

-- User favorites (want to go)
CREATE TABLE IF NOT EXISTS favorites (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    venue_id INTEGER NOT NULL,
    date_saved TEXT DEFAULT (datetime('now')),
    notes TEXT,
    FOREIGN KEY (venue_id) REFERENCES venues(id) ON DELETE CASCADE
);

-- Visit history (already went)
CREATE TABLE IF NOT EXISTS history (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    venue_id INTEGER NOT NULL,
    visit_date TEXT NOT NULL,  -- Date of actual visit (ISO 8601)
    rating INTEGER CHECK(rating >= 1 AND rating <= 5),
    review_text TEXT,
    FOREIGN KEY (venue_id) REFERENCES venues(id) ON DELETE SET NULL
);

-- Configuration storage
CREATE TABLE IF NOT EXISTS config (
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL,
    updated_at TEXT DEFAULT (datetime('now'))
);

-- Scraping sources
CREATE TABLE IF NOT EXISTS sources (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    url TEXT UNIQUE NOT NULL,
    source_name TEXT NOT NULL,
    parser_class TEXT NOT NULL,  -- Python class name for parser
    is_active INTEGER DEFAULT 1,
    last_scraped TEXT,
    scrape_success_count INTEGER DEFAULT 0,
    scrape_failure_count INTEGER DEFAULT 0
);

-- Performance indexes
CREATE INDEX IF NOT EXISTS idx_venues_type ON venues(type);
CREATE INDEX IF NOT EXISTS idx_venues_price ON venues(price_level);
CREATE INDEX IF NOT EXISTS idx_venues_city ON venues(city);
CREATE INDEX IF NOT EXISTS idx_venues_zip ON venues(zip_code);
CREATE INDEX IF NOT EXISTS idx_venues_active ON venues(is_active);
CREATE INDEX IF NOT EXISTS idx_venues_source ON venues(source_name);
CREATE INDEX IF NOT EXISTS idx_history_venue ON history(venue_id);
CREATE INDEX IF NOT EXISTS idx_history_date ON history(visit_date);
CREATE INDEX IF NOT EXISTS idx_favorites_venue ON favorites(venue_id);

-- Default configuration values
INSERT OR IGNORE INTO config (key, value) VALUES ('home_zip_code', '94024');
INSERT OR IGNORE INTO config (key, value) VALUES ('default_radius_miles', '15');
INSERT OR IGNORE INTO config (key, value) VALUES ('last_refresh', '1970-01-01T00:00:00');

-- Default data sources
INSERT OR IGNORE INTO sources (url, source_name, parser_class) VALUES
    ('https://www.almanacnews.com/food/', 'paloaltoonline', 'AlmanacScraper');
