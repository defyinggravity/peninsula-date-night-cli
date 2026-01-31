---
title: Peninsula Date Night CLI Suggester
type: feat
date: 2026-01-31
---

# Peninsula Date Night CLI Suggester

Build a command-line tool that suggests unique date night activities in the Peninsula (Los Altos, Mountain View) by aggregating content from local blogs and Peninsula food/lifestyle influencers, storing suggestions in a local database with filtering, favorites, and history tracking.

## Overview

A Python CLI tool that helps discover date night experiences (cooking classes, live music, escape rooms, unique dining) by:
- **Scraping Palo Alto Online/Almanac** for local date ideas
- **Monitoring key Peninsula influencers** via YouTube API + manual curation
- **User's home base:** Los Altos (zip code 94024)
- Storing venues in SQLite with price, type, location metadata
- Filtering by price range, distance (from zip code 94024), activity type
- "Surprise me" random suggestion mode
- Saving favorites and tracking visit history with ratings
- Calendar integration via iCal export

**Tech Stack:** Python 3.9+, SQLite, argparse, requests, BeautifulSoup4, Nominatim (geocoding), YouTube Data API v3

### Data Sources Strategy

**Tier 1: Blog Scraping (Automated)**
- ✅ Palo Alto Online / Almanac (static HTML scraping)
- ✅ Peninsula Foodist blog (RSS feed if available)

**Tier 2: YouTube API (Automated)**
- ✅ @feedmeimei (472K Instagram, 2M YouTube) - API available
- Cost: Free (10K quota units/day)

**Tier 3: Manual Curation (Weekly workflow)**
Top Peninsula influencers to monitor manually:
- @siliconvalley.foodies (141.9K) - Peninsula coverage including Los Altos
- @peninsulafoodist (Peninsula-exclusive)
- @paloaltofoodie (13.9K) - Palo Alto hyper-local
- @sophiaxwhatever (43.6K) - SF/Peninsula
- @bayarea.foodies (313.2K)

**Why Manual?** Instagram, TikTok, and X/Twitter have no public APIs or prohibitively expensive scraping costs ($50-100/month). Manual curation (1-2 hours/week) is more cost-effective and legally compliant.

## Problem Statement / Motivation

Finding unique, local date night activities requires manually browsing multiple blogs, event calendars, and social media. This tool consolidates Peninsula date ideas into a searchable, filterable database with personalized tracking (favorites, history) and smart suggestions.

**Why this matters:**
- Saves time discovering new experiences vs. defaulting to familiar spots
- Surfaces hidden gems from local blogs that might be missed
- Tracks what you've tried and loved (no repeats unless intentional)
- Quick decision-making with "surprise me" random mode

## Proposed Solution

### High-Level Architecture

```
┌─────────────────────┐
│   User (CLI)        │
│  $ datenight search │
└──────────┬──────────┘
           │
           ▼
┌──────────────────────────────────────┐
│         CLI Layer (argparse)         │
│  Commands: search, refresh,          │
│  favorites, history, surprise        │
└──────────┬───────────────────────────┘
           │
           ▼
┌──────────────────────────────────────┐
│      Business Logic Layer            │
│  - Search/Filter Engine              │
│  - Random Selector                   │
│  - Favorites Manager                 │
│  - History Tracker                   │
│  - Distance Calculator               │
└──────────┬───────────────────────────┘
           │
           ├──────────────┬─────────────┐
           ▼              ▼             ▼
┌─────────────────┐ ┌──────────┐ ┌─────────────┐
│  Data Layer     │ │ Scrapers │ │  Calendar   │
│  (SQLite)       │ │ Layer    │ │  (iCal)     │
│  - DateManager  │ │          │ │             │
└─────────────────┘ └──────────┘ └─────────────┘
                         │
                         ▼
                  ┌─────────────┐
                  │  Blog HTML  │
                  │  (Almanac)  │
                  └─────────────┘
```

### Core Components

1. **CLI Interface** (`src/cli.py`)
   - argparse command structure (following accessiq pattern)
   - Commands: search, surprise, refresh, favorites, history, config
   - Table-formatted output with optional --json flag

2. **Data Manager** (`src/database/date_manager.py`)
   - Follows medical-radar DataManager pattern
   - SQLite operations with context management
   - CRUD for venues, favorites, history, config

3. **Scraper Engine** (`src/scrapers/`)
   - BaseScraper with retry logic (from The Ultimate Curator pattern)
   - AlmanacScraper for Palo Alto Online
   - Exponential backoff, rate limiting (1s between requests)
   - HTML parsing with BeautifulSoup4

4. **Search/Filter Engine** (`src/filters/search.py`)
   - Multi-criteria filtering (type, price, distance, rating)
   - Dynamic SQL query building with parameterized queries
   - Distance calculation from zip code centroid

5. **Favorites & History** (`src/tracking/`)
   - Favorites CRUD operations
   - Visit logging with 1-5 star ratings
   - Aggregate statistics

6. **Calendar Integration** (`src/calendar/ical_export.py`)
   - Generate .ics files for venues
   - Include venue details, address, URL in event description

7. **YouTube API Integration** (`src/influencers/youtube_collector.py`)
   - Monitor @feedmeimei channel for Peninsula content
   - Extract venue mentions from video descriptions
   - YouTube Data API v3 (free tier: 10K quota units/day)
   - Cache API responses to minimize quota usage

8. **Manual Curation Workflow** (`src/influencers/manual_import.py`)
   - CLI command: `datenight influencers add URL --source instagram`
   - Parse Instagram/TikTok post URLs
   - Extract venue name, location, description
   - Prompt user for missing data (type, price)
   - Weekly monitoring checklist (tracked in database)

## Technical Approach

### Database Schema

**File:** `docs/SCHEMA.sql`

```sql
-- Venues discovered from scraping
CREATE TABLE venues (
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
    url TEXT UNIQUE NOT NULL,  -- Source blog post URL
    source_name TEXT,  -- 'paloaltoonline'
    date_discovered TEXT DEFAULT (datetime('now')),  -- ISO 8601
    last_updated TEXT DEFAULT (datetime('now')),
    is_active INTEGER DEFAULT 1,  -- 0 if venue closed
    aggregate_rating REAL,  -- Avg of user ratings
    visit_count INTEGER DEFAULT 0
);

-- User favorites (want to go)
CREATE TABLE favorites (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    venue_id INTEGER NOT NULL,
    date_saved TEXT DEFAULT (datetime('now')),
    notes TEXT,
    FOREIGN KEY (venue_id) REFERENCES venues(id) ON DELETE CASCADE
);

-- Visit history (already went)
CREATE TABLE history (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    venue_id INTEGER NOT NULL,
    visit_date TEXT NOT NULL,  -- Date of actual visit
    rating INTEGER CHECK(rating >= 1 AND rating <= 5),
    review_text TEXT,
    FOREIGN KEY (venue_id) REFERENCES venues(id) ON DELETE SET NULL
);

-- Configuration storage
CREATE TABLE config (
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL,
    updated_at TEXT DEFAULT (datetime('now'))
);
-- Keys: 'home_zip_code', 'home_latitude', 'home_longitude', 'default_radius_miles'

-- Scraping sources
CREATE TABLE sources (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    url TEXT UNIQUE NOT NULL,
    source_name TEXT NOT NULL,
    parser_class TEXT NOT NULL,  -- Python class name
    is_active INTEGER DEFAULT 1,
    last_scraped TEXT,
    scrape_success_count INTEGER DEFAULT 0,
    scrape_failure_count INTEGER DEFAULT 0
);

-- Performance indexes
CREATE INDEX idx_venues_type ON venues(type);
CREATE INDEX idx_venues_price ON venues(price_level);
CREATE INDEX idx_venues_city ON venues(city);
CREATE INDEX idx_venues_zip ON venues(zip_code);
CREATE INDEX idx_venues_active ON venues(is_active);
CREATE INDEX idx_history_venue ON history(venue_id);
CREATE INDEX idx_favorites_venue ON favorites(venue_id);
```

### CLI Command Structure

**File:** `src/cli.py` (following accessiq pattern)

```bash
# Setup (first time)
$ datenight config init
> Enter your zip code: 94040
> Enter default search radius (miles): 15
> Configuration saved!

# Refresh data (manual)
$ datenight refresh
> Scraping Palo Alto Online...
> Found 23 new venues, updated 5 existing
> Geocoded 18 addresses
> Refresh complete! (42s)

# Search with filters
$ datenight search --type dining --price 2 --radius 10
ID  Name                    Type     Price  Distance  Rating  City
1   Evvia Estiatorio       dining   $$     3.2 mi    4.5★    Palo Alto
2   The Lexington House    dining   $$     5.1 mi    4.3★    Los Altos
3   Scratch Restaurant     dining   $$     7.8 mi    4.7★    Mountain View

# Random "surprise me" mode
$ datenight surprise --type activity
> 🎲 Surprise! Try this tonight:
>
> The Dish Trail at Stanford
> Type: activity (hiking)
> Distance: 4.2 miles from home
> Price: $ (free)
> Description: Scenic 3.7-mile loop with bay views...
> URL: https://www.almanacnews.com/...
>
> Add to favorites? [y/N]:

# Favorites management
$ datenight favorites add 1
> Added "Evvia Estiatorio" to favorites!

$ datenight favorites list
ID  Name                    Type     Price  Distance  Added
1   Evvia Estiatorio       dining   $$     3.2 mi    2026-01-15
2   The Dish Trail         activity $      4.2 mi    2026-01-20

# Log a visit with rating
$ datenight history log 1 --date 2026-01-28 --rating 5 --notes "Amazing moussaka!"
> Logged visit to Evvia Estiatorio (5★)

$ datenight history list
Date        Venue                 Rating  Notes
2026-01-28  Evvia Estiatorio     5★      Amazing moussaka!
2026-01-14  The Dish Trail       4★      Great sunset views

# Calendar export
$ datenight calendar export 1 --date 2026-02-14 --time 19:00
> Exported to: datenight_evvia_estiatorio_2026-02-14.ics
> Import this file to your calendar app

# Database statistics
$ datenight db stats
Venues: 127 total (112 active, 15 inactive)
Favorites: 8
History: 23 visits (avg rating: 4.3★)
Last refresh: 2026-01-30 14:23
```

### Scraper Implementation

**File:** `src/scrapers/base_scraper.py`

```python
"""Base scraper with retry logic and rate limiting."""
import time
import logging
import requests
from abc import ABC, abstractmethod
from typing import List, Dict, Optional
from bs4 import BeautifulSoup

logger = logging.getLogger(__name__)

class BaseScraper(ABC):
    """
    Base class for all blog scrapers.
    Implements retry logic with exponential backoff (from Curator pattern).
    """

    # Configuration
    TIMEOUT = 30  # seconds
    MAX_RETRIES = 3
    INITIAL_BACKOFF = 2  # seconds
    RATE_LIMIT_DELAY = 1.0  # seconds between requests
    USER_AGENT = 'DateNightCLI/1.0 (+https://github.com/yourname/datenight-cli)'

    def __init__(self, source_url: str):
        self.source_url = source_url
        self.session = requests.Session()
        self.session.headers.update({'User-Agent': self.USER_AGENT})

    def fetch_with_retry(self, url: str) -> Optional[bytes]:
        """
        Fetch URL with exponential backoff retry logic.

        Returns:
            Response content bytes, or None if all retries failed
        """
        for attempt in range(self.MAX_RETRIES):
            try:
                if attempt > 0:
                    backoff = self.INITIAL_BACKOFF ** attempt
                    logger.info(f"Retry {attempt}/{self.MAX_RETRIES} after {backoff}s")
                    time.sleep(backoff)

                response = self.session.get(url, timeout=self.TIMEOUT)

                if response.status_code == 200:
                    time.sleep(self.RATE_LIMIT_DELAY)  # Be polite
                    return response.content
                elif response.status_code in [429, 503]:
                    logger.warning(f"Rate limited (HTTP {response.status_code})")
                    continue
                else:
                    logger.error(f"HTTP {response.status_code} for {url}")
                    return None

            except requests.Timeout:
                logger.warning(f"Timeout on attempt {attempt + 1}")
            except requests.RequestException as e:
                logger.error(f"Request error: {e}")

        logger.error(f"All retries failed for {url}")
        return None

    @abstractmethod
    def parse_venues(self, html: bytes) -> List[Dict]:
        """
        Parse HTML to extract venue data.

        Returns:
            List of venue dicts with keys:
            - name (required)
            - type (required)
            - price_level (required, 1-4)
            - description
            - address
            - city
            - url (required)
        """
        pass

    def scrape(self) -> List[Dict]:
        """Main scraping workflow."""
        logger.info(f"Scraping {self.source_url}")
        html = self.fetch_with_retry(self.source_url)

        if not html:
            logger.error("Failed to fetch HTML")
            return []

        try:
            venues = self.parse_venues(html)
            logger.info(f"Parsed {len(venues)} venues")
            return venues
        except Exception as e:
            logger.error(f"Parsing error: {e}", exc_info=True)
            return []
```

**File:** `src/scrapers/almanac_scraper.py`

```python
"""Scraper for Palo Alto Online / Almanac."""
from typing import List, Dict
from bs4 import BeautifulSoup
from .base_scraper import BaseScraper

class AlmanacScraper(BaseScraper):
    """
    Scraper for https://www.almanacnews.com/

    Target pages:
    - Arts & Entertainment section
    - Food & Drink section
    - Events calendar
    """

    def parse_venues(self, html: bytes) -> List[Dict]:
        """
        Parse Almanac HTML structure.

        Example structure (as of 2026-01):
        <article class="post">
            <h2 class="entry-title"><a href="...">Venue Name</a></h2>
            <div class="entry-content">
                <p>Description text...</p>
                <p>Address: 123 Main St, Palo Alto, CA</p>
                <p>Price: $$</p>
            </div>
        </article>
        """
        soup = BeautifulSoup(html, 'html.parser')
        venues = []

        # Find all article elements (posts)
        articles = soup.find_all('article', class_='post')

        for article in articles:
            try:
                venue = self._parse_article(article)
                if venue:
                    venues.append(venue)
            except Exception as e:
                self.logger.warning(f"Failed to parse article: {e}")
                continue

        return venues

    def _parse_article(self, article) -> Optional[Dict]:
        """Parse a single article element."""
        # Extract title and URL
        title_elem = article.find('h2', class_='entry-title')
        if not title_elem:
            return None

        link = title_elem.find('a')
        name = link.get_text(strip=True)
        url = link.get('href')

        # Extract content
        content = article.find('div', class_='entry-content')
        if not content:
            return None

        description = content.get_text(strip=True)

        # Extract metadata from description text
        # (This is blog-specific heuristics)
        venue = {
            'name': name,
            'url': url,
            'description': description[:500],  # Truncate
            'type': self._infer_type(description),
            'price_level': self._infer_price(description),
            'address': self._extract_address(description),
            'city': self._extract_city(description),
        }

        return venue

    def _infer_type(self, text: str) -> str:
        """Infer venue type from description text."""
        text_lower = text.lower()

        if any(word in text_lower for word in ['restaurant', 'dining', 'cuisine', 'menu']):
            return 'dining'
        elif any(word in text_lower for word in ['music', 'concert', 'band', 'show']):
            return 'live_music'
        elif any(word in text_lower for word in ['cooking class', 'culinary', 'kitchen']):
            return 'cooking_class'
        elif any(word in text_lower for word in ['escape room', 'puzzle', 'mystery']):
            return 'escape_room'
        elif any(word in text_lower for word in ['hike', 'trail', 'outdoor', 'park']):
            return 'activity'
        elif any(word in text_lower for word in ['bar', 'brewery', 'wine', 'cocktail']):
            return 'drinks'
        else:
            return 'other'

    def _infer_price(self, text: str) -> int:
        """Infer price level from text."""
        if '$$$$' in text:
            return 4
        elif '$$$' in text:
            return 3
        elif '$$' in text:
            return 2
        elif '$' in text or 'free' in text.lower():
            return 1
        else:
            return 2  # Default to moderate

    def _extract_address(self, text: str) -> Optional[str]:
        """Extract address from text (naive implementation)."""
        # Look for "Address: ..." pattern
        import re
        match = re.search(r'Address:\s*(.+?)(?:\n|$)', text, re.IGNORECASE)
        if match:
            return match.group(1).strip()
        return None

    def _extract_city(self, text: str) -> str:
        """Extract city from text."""
        text_lower = text.lower()

        if 'los altos' in text_lower:
            return 'Los Altos'
        elif 'mountain view' in text_lower:
            return 'Mountain View'
        elif 'palo alto' in text_lower:
            return 'Palo Alto'
        elif 'menlo park' in text_lower:
            return 'Menlo Park'
        else:
            return 'Peninsula'  # Default
```

### Distance Calculation (Zip Code-Based)

**File:** `src/filters/distance.py`

```python
"""Distance calculation from zip code centroids."""
import math
from typing import Tuple, Optional

# Zip code centroids (lat, lon) for Peninsula
ZIP_CODE_COORDS = {
    '94040': (37.3861, -122.0839),  # Mountain View
    '94041': (37.3896, -122.0813),  # Mountain View
    '94043': (37.4192, -122.0574),  # Mountain View
    '94022': (37.4419, -122.1430),  # Los Altos
    '94024': (37.4029, -122.1163),  # Los Altos
    '94301': (37.4419, -122.1430),  # Palo Alto
    '94303': (37.4337, -122.1263),  # Palo Alto
    '94305': (37.4274, -122.1697),  # Stanford
    # Add more as needed
}

def get_zip_coords(zip_code: str) -> Optional[Tuple[float, float]]:
    """Get lat/lon for a zip code."""
    return ZIP_CODE_COORDS.get(zip_code)

def haversine_distance(lat1: float, lon1: float,
                       lat2: float, lon2: float) -> float:
    """
    Calculate straight-line distance between two points in miles.

    Uses Haversine formula:
    https://en.wikipedia.org/wiki/Haversine_formula
    """
    R = 3959  # Earth radius in miles

    # Convert to radians
    lat1, lon1, lat2, lon2 = map(math.radians, [lat1, lon1, lat2, lon2])

    # Haversine formula
    dlat = lat2 - lat1
    dlon = lon2 - lon1
    a = math.sin(dlat/2)**2 + math.cos(lat1) * math.cos(lat2) * math.sin(dlon/2)**2
    c = 2 * math.asin(math.sqrt(a))

    return R * c

def calculate_distance_from_home(venue_lat: float, venue_lon: float,
                                  home_zip: str) -> Optional[float]:
    """
    Calculate distance from home zip code to venue.

    Returns:
        Distance in miles, or None if home zip not in database
    """
    home_coords = get_zip_coords(home_zip)
    if not home_coords:
        return None

    return haversine_distance(home_coords[0], home_coords[1],
                             venue_lat, venue_lon)
```

### Geocoding Integration

**File:** `src/geocoding/nominatim.py`

```python
"""Geocoding using Nominatim (OpenStreetMap)."""
import time
import logging
import requests
from typing import Optional, Tuple

logger = logging.getLogger(__name__)

class NominatimGeocoder:
    """
    Free geocoding via OpenStreetMap Nominatim API.

    Usage policy: https://operations.osmfoundation.org/policies/nominatim/
    - Max 1 request per second
    - Provide descriptive User-Agent
    """

    BASE_URL = "https://nominatim.openstreetmap.org/search"
    RATE_LIMIT = 1.1  # seconds between requests (slightly over 1s to be safe)

    def __init__(self):
        self.last_request_time = 0
        self.user_agent = 'DateNightCLI/1.0 (educational project)'

    def geocode(self, address: str) -> Optional[Tuple[float, float]]:
        """
        Geocode an address to lat/lon coordinates.

        Args:
            address: Full address string (e.g., "123 Main St, Palo Alto, CA")

        Returns:
            Tuple of (latitude, longitude) or None if not found
        """
        # Enforce rate limit
        elapsed = time.time() - self.last_request_time
        if elapsed < self.RATE_LIMIT:
            time.sleep(self.RATE_LIMIT - elapsed)

        params = {
            'q': address,
            'format': 'json',
            'limit': 1,
            'addressdetails': 1
        }

        headers = {
            'User-Agent': self.user_agent
        }

        try:
            response = requests.get(self.BASE_URL, params=params,
                                   headers=headers, timeout=10)
            self.last_request_time = time.time()

            if response.status_code == 200:
                data = response.json()
                if data:
                    lat = float(data[0]['lat'])
                    lon = float(data[0]['lon'])
                    logger.info(f"Geocoded '{address}' to ({lat:.4f}, {lon:.4f})")
                    return (lat, lon)

            logger.warning(f"Geocoding failed for '{address}': {response.status_code}")
            return None

        except Exception as e:
            logger.error(f"Geocoding error for '{address}': {e}")
            return None
```

## Implementation Phases

### Phase 1: Foundation (Days 1-2)

**Sprint Goal:** Database + basic CLI skeleton

**Tasks:**
- [ ] Create project structure (src/, tests/, docs/)
- [ ] Write `docs/SCHEMA.sql` with all tables
- [ ] Implement `src/database/date_manager.py` (DataManager pattern)
  - Connection management with context manager
  - CRUD operations for venues, favorites, history, config
  - Dynamic filter query builder
- [ ] Implement `src/cli.py` skeleton (argparse structure)
- [ ] Write unit tests for DateManager (test_date_manager.py)
- [ ] Initialize git repo, first commit

**Critical Files:**
- `src/database/date_manager.py` (~300 lines)
- `docs/SCHEMA.sql` (~150 lines)
- `src/cli.py` (skeleton, ~100 lines)
- `tests/test_date_manager.py` (~200 lines)

**Verification:**
```bash
python -m pytest tests/test_date_manager.py -v
python src/cli.py --help  # Should show command structure
```

---

### Phase 2: Scraping Engine (Days 3-4)

**Sprint Goal:** Scrape Palo Alto Online and populate database

**Tasks:**
- [ ] Implement `src/scrapers/base_scraper.py` (retry logic, rate limiting)
- [ ] Implement `src/scrapers/almanac_scraper.py` (blog-specific parser)
- [ ] Save HTML fixture to `tests/fixtures/almanac_2026.html`
- [ ] Write scraper unit tests (test fixtures, no live HTTP)
- [ ] Implement `src/cli.py refresh` command
  - Call scraper
  - Insert venues into database
  - Handle duplicates (skip if URL exists)
  - Show progress summary
- [ ] Manual test: Run refresh, verify venues inserted

**Critical Files:**
- `src/scrapers/base_scraper.py` (~200 lines)
- `src/scrapers/almanac_scraper.py` (~300 lines)
- `tests/test_scrapers.py` (~150 lines)
- `tests/fixtures/almanac_2026.html` (saved HTML)

**Verification:**
```bash
python -m pytest tests/test_scrapers.py -v
python src/cli.py refresh
sqlite3 data/datenight.db "SELECT COUNT(*) FROM venues;"
```

---

### Phase 3: Search & Filtering (Day 5)

**Sprint Goal:** Core search functionality with filters

**Tasks:**
- [ ] Implement `src/filters/search.py`
  - Build SQL queries dynamically based on filters
  - Handle missing filters gracefully
  - Sort options (distance, rating, name)
- [ ] Implement `src/filters/distance.py` (Haversine calculation)
- [ ] Add zip code centroid lookup table
- [ ] Implement `src/cli.py search` command
  - Parse filter arguments (--type, --price, --radius)
  - Format output as table
  - Support --json flag for structured output
- [ ] Write search unit tests

**Critical Files:**
- `src/filters/search.py` (~200 lines)
- `src/filters/distance.py` (~100 lines)
- `tests/test_search.py` (~150 lines)

**Verification:**
```bash
python src/cli.py search --type dining --price 2 --radius 10
python src/cli.py search --json | jq '.[]'
```

---

### Phase 4: Geocoding (Day 6)

**Sprint Goal:** Geocode venue addresses for distance filtering

**Tasks:**
- [ ] Implement `src/geocoding/nominatim.py` (Nominatim API client)
- [ ] Add geocoding step to refresh workflow
  - For each new venue with address, geocode to lat/lon
  - Store in venues table
  - Respect 1 req/sec rate limit
  - Handle failures gracefully (log warning, skip venue)
- [ ] Add distance calculation to search results
- [ ] Test with real addresses

**Critical Files:**
- `src/geocoding/nominatim.py` (~150 lines)
- Updated `src/cli.py` refresh command (~50 lines added)

**Verification:**
```bash
python src/cli.py refresh  # Should show "Geocoding 23 addresses..."
python src/cli.py search --radius 5  # Should show distances
```

---

### Phase 5: Favorites & History (Day 7)

**Sprint Goal:** User tracking features

**Tasks:**
- [ ] Implement `src/tracking/favorites.py`
  - Add favorite (by venue ID)
  - Remove favorite
  - List favorites
- [ ] Implement `src/tracking/history.py`
  - Log visit with rating
  - List history with filters
  - Calculate statistics (avg rating, visit count)
- [ ] Add CLI commands:
  - `datenight favorites add/remove/list`
  - `datenight history log/list/stats`
- [ ] Update venue aggregate_rating after new history entry
- [ ] Write unit tests

**Critical Files:**
- `src/tracking/favorites.py` (~150 lines)
- `src/tracking/history.py` (~200 lines)
- Updated `src/cli.py` (~100 lines added)
- `tests/test_tracking.py` (~150 lines)

**Verification:**
```bash
python src/cli.py search --type dining
python src/cli.py favorites add 1
python src/cli.py favorites list
python src/cli.py history log 1 --date 2026-01-28 --rating 5
python src/cli.py history list
```

---

### Phase 6: Random Mode & Calendar (Day 8)

**Sprint Goal:** "Surprise me" and calendar export

**Tasks:**
- [ ] Implement `src/filters/random_selector.py`
  - Pure random selection from filtered pool
  - Exclude recently visited (optional flag)
  - Format single venue output
- [ ] Implement `src/calendar/ical_export.py`
  - Generate .ics file for a venue
  - Include venue details in event description
  - Allow custom date/time
- [ ] Add CLI commands:
  - `datenight surprise [--type] [--price]`
  - `datenight calendar export VENUE_ID --date DATE --time TIME`
- [ ] Write tests

**Critical Files:**
- `src/filters/random_selector.py` (~100 lines)
- `src/calendar/ical_export.py` (~150 lines)
- Updated `src/cli.py` (~80 lines added)

**Verification:**
```bash
python src/cli.py surprise --type activity
python src/cli.py calendar export 1 --date 2026-02-14 --time 19:00
# Verify .ics file can be imported to Calendar.app
```

---

### Phase 7: YouTube API & Manual Curation (Days 9-10)

**Sprint Goal:** Add influencer data sources (YouTube API + manual import workflow)

**Tasks:**
- [ ] Set up YouTube Data API v3 credentials
  - Create Google Cloud project
  - Enable YouTube Data API v3
  - Generate API key
  - Store in `.env` file
- [ ] Implement `src/influencers/youtube_collector.py`
  - Search for @feedmeimei videos mentioning Peninsula locations
  - Extract venue mentions from video titles/descriptions
  - Parse location, venue name, activity type
  - Store in venues table with source='youtube:feedmeimei'
- [ ] Implement `src/influencers/manual_import.py`
  - CLI command: `datenight influencers add URL`
  - Support Instagram/TikTok post URLs
  - Interactive prompt for venue details (name, type, price, city)
  - Validate and insert into database
- [ ] Create `docs/INFLUENCER_MONITORING.md`
  - List of top 5 Peninsula influencers to monitor
  - Weekly checklist template
  - Screenshots/examples of target content
- [ ] Add CLI commands:
  - `datenight refresh --youtube` (fetch from YouTube API)
  - `datenight influencers add URL [--source instagram]`
  - `datenight influencers list` (show monitoring checklist)
- [ ] Write tests for YouTube API integration (mock responses)

**Critical Files:**
- `src/influencers/youtube_collector.py` (~250 lines)
- `src/influencers/manual_import.py` (~200 lines)
- `docs/INFLUENCER_MONITORING.md` (~300 lines)
- `.env.example` (add YOUTUBE_API_KEY)
- `tests/test_youtube_collector.py` (~150 lines)

**Verification:**
```bash
# YouTube API
python src/cli.py refresh --youtube
sqlite3 data/datenight.db "SELECT * FROM venues WHERE source LIKE 'youtube%';"

# Manual import
python src/cli.py influencers add "https://www.instagram.com/p/ABC123" --source instagram
python src/cli.py influencers list
```

**API Costs:**
- YouTube Data API v3: FREE (10,000 quota units/day)
- Typical usage: ~100 units per search query
- Estimated: 100 queries/day fits within free tier

---

### Phase 8: Config Management & Polish (Days 11-12)

**Sprint Goal:** Configuration wizard, error handling, documentation

**Tasks:**
- [ ] Implement `src/config/manager.py`
  - Interactive setup wizard (prompt for zip code, radius)
  - Get/set config values
  - Validate inputs (zip code format, radius > 0)
- [ ] Add CLI commands:
  - `datenight config init` (first-time setup)
  - `datenight config show`
  - `datenight config set KEY VALUE`
- [ ] Add `datenight db stats` command (show database statistics)
- [ ] Improve error messages (user-friendly, actionable)
- [ ] Add logging configuration (file + console)
- [ ] Write comprehensive README.md
- [ ] Write docs/USER_GUIDE.md
- [ ] Final integration testing

**Critical Files:**
- `src/config/manager.py` (~150 lines)
- `README.md` (~300 lines)
- `docs/USER_GUIDE.md` (~400 lines)
- `docs/DEVELOPMENT.md` (~200 lines)

**Verification:**
```bash
python src/cli.py config init  # Interactive wizard
python src/cli.py db stats
python src/cli.py --help  # All commands documented
```

---

### Phase 9: Testing & Deployment (Days 13-14)

**Sprint Goal:** Comprehensive testing, packaging, release

**Tasks:**
- [ ] Write integration tests (`tests/integration/`)
  - Full workflow: refresh → search → favorites → history
  - Mock HTTP responses for scrapers
  - Test error scenarios (network failures, bad data)
- [ ] Add `setup.py` for pip installation
- [ ] Add `requirements.txt` (pin versions)
- [ ] Create `.env.example` with config template
- [ ] Run full test suite with coverage report (target 80%+)
- [ ] Manual end-to-end testing
- [ ] Create GitHub repo, push code
- [ ] Tag v1.0.0 release

**Verification:**
```bash
python -m pytest tests/ -v --cov=src --cov-report=html
pip install -e .
datenight --version  # Should show 1.0.0
datenight config init  # End-to-end workflow
```

## Acceptance Criteria

### Functional Requirements

- [ ] **Data Collection**: Successfully scrape Palo Alto Online for ≥50 unique venues
- [ ] **Search**: Filter venues by type (dining/activity/etc.), price ($-$$$$), distance (from zip code)
- [ ] **Random Mode**: Generate random suggestion with optional type/price filters
- [ ] **Favorites**: Save/remove/list favorite venues
- [ ] **History**: Log visits with ratings (1-5 stars), view history list
- [ ] **Calendar**: Export venue to .ics file with custom date/time
- [ ] **Config**: Interactive setup wizard for zip code and default radius
- [ ] **Database**: SQLite persistence with proper indexes, no corruption

### Non-Functional Requirements

- [ ] **Performance**: Search queries return in <1 second for databases with <500 venues
- [ ] **Reliability**: Scraper handles HTTP errors gracefully (retry 3x with exponential backoff)
- [ ] **Usability**: Clear error messages, helpful CLI help text, table-formatted output
- [ ] **Privacy**: All data stored locally, no external analytics or tracking
- [ ] **Maintainability**: Files under 500 lines, clear module boundaries, type hints
- [ ] **Testability**: 80%+ test coverage, mocked HTTP for scrapers

### Quality Gates

- [ ] **Test Coverage**: ≥80% line coverage (`pytest --cov`)
- [ ] **Code Quality**: No linting errors (`flake8 src/`)
- [ ] **Type Safety**: No mypy errors (`mypy src/`)
- [ ] **Documentation**: README with installation, CLI reference, examples
- [ ] **Git History**: Clean commits, descriptive messages, no secrets committed

## Success Metrics

- **Venue Database Size**: Target 100+ unique venues after initial scrape
- **Search Relevance**: 90%+ of search results match user's filter criteria (manual validation)
- **Scraping Success Rate**: ≥95% of scraping attempts succeed (within 3 retries)
- **User Satisfaction**: Can discover a new date night idea in <2 minutes (setup → search → export)

## Technical Considerations

### Dependencies

**Production:**
```txt
requests>=2.31.0
beautifulsoup4>=4.12.0
python-dotenv>=1.0.0
icalendar>=5.0.0
```

**Development:**
```txt
pytest>=8.0.0
pytest-cov>=4.1.0
black>=24.0.0
flake8>=7.0.0
mypy>=1.8.0
```

### File Structure

```
date-night-cli/
├── README.md
├── requirements.txt
├── setup.py
├── .env.example
├── .gitignore
├── data/
│   ├── datenight.db          # SQLite database (gitignored)
│   └── cache/                # Scraper cache (optional, gitignored)
├── docs/
│   ├── SCHEMA.sql            # Database schema
│   ├── USER_GUIDE.md         # User documentation
│   ├── DEVELOPMENT.md        # Developer setup
│   └── ARCHITECTURE.md       # System design
├── src/
│   ├── __init__.py
│   ├── cli.py                # Main CLI entry point (argparse)
│   ├── config/
│   │   ├── __init__.py
│   │   └── manager.py        # Config management
│   ├── database/
│   │   ├── __init__.py
│   │   └── date_manager.py   # DataManager pattern (SQLite ops)
│   ├── scrapers/
│   │   ├── __init__.py
│   │   ├── base_scraper.py   # Base class with retry logic
│   │   └── almanac_scraper.py # Palo Alto Online scraper
│   ├── geocoding/
│   │   ├── __init__.py
│   │   └── nominatim.py      # Nominatim geocoder
│   ├── filters/
│   │   ├── __init__.py
│   │   ├── search.py         # Search/filter engine
│   │   ├── distance.py       # Haversine distance calc
│   │   └── random_selector.py # Random suggestion
│   ├── tracking/
│   │   ├── __init__.py
│   │   ├── favorites.py      # Favorites CRUD
│   │   └── history.py        # History tracking
│   └── calendar/
│       ├── __init__.py
│       └── ical_export.py    # iCalendar export
├── tests/
│   ├── __init__.py
│   ├── conftest.py           # Pytest config
│   ├── fixtures/
│   │   ├── almanac_2026.html # Blog HTML snapshot
│   │   └── sample_venues.json
│   ├── unit/
│   │   ├── test_date_manager.py
│   │   ├── test_scrapers.py
│   │   ├── test_search.py
│   │   ├── test_distance.py
│   │   └── test_tracking.py
│   └── integration/
│       └── test_full_workflow.py
└── scripts/
    ├── init_db.py            # Initialize database
    └── populate_test_data.py # Generate test data
```

**Total estimated LOC:** ~2,500 (all files under 500 lines per CLAUDE.md)

### Error Handling Strategy

| Error Type | Handling |
|------------|----------|
| **Network errors** | Retry 3x with exponential backoff (2s, 4s, 8s), then log failure and continue |
| **Parsing errors** | Log warning, skip venue, continue scraping other venues |
| **Database errors** | Rollback transaction, show user-friendly error, exit with code 4 |
| **Missing config** | Prompt user to run `datenight config init`, exit with code 3 |
| **Invalid input** | Show validation error with example, exit with code 2 |
| **Geocoding failures** | Log warning, store venue without coordinates, show "Distance unavailable" |

### Logging Strategy

**File:** `~/.local/share/datenight/datenight.log`

**Levels:**
- `DEBUG`: HTTP requests, SQL queries, detailed parsing steps
- `INFO`: Scraping started/completed, venues added, commands executed
- `WARNING`: Parsing failures, geocoding failures, rate limiting
- `ERROR`: Critical failures, database corruption, network errors

**Console output:** INFO and higher (no DEBUG spam)

## Dependencies & Risks

### Dependencies

- **Python 3.9+**: Required for type hints, pathlib features
- **Palo Alto Online structure**: Scraper relies on current HTML structure (may change)
- **Nominatim availability**: Free tier has rate limits (1 req/sec), may go down
- **User's zip code database**: Only includes ~20 Peninsula zips initially

### Risks

| Risk | Impact | Mitigation |
|------|--------|------------|
| **Blog changes HTML structure** | High (scraper breaks) | Save HTML fixtures, write tests, monitor scrape success rate |
| **Nominatim rate limiting** | Medium (geocoding fails) | Respect 1 req/sec limit, cache results, fallback to manual coords |
| **Venue closures** | Low (stale data) | Mark as inactive rather than delete, allow user to report closures |
| **Duplicate venues** | Medium (cluttered DB) | Use URL as unique key, document manual deduplication process |
| **User abandons tool** | Low (MVP risk) | Focus on quick value (search works immediately after first refresh) |

## Future Enhancements (Post-MVP)

### v1.1 - Enhanced UX
- Interactive result selection (arrow keys to navigate)
- Rich terminal formatting (colors, emoji)
- Google Calendar OAuth integration (vs. iCal export)
- Auto-refresh prompt if data >7 days old

### v1.2 - Intelligent Recommendations
- Weighted random mode (prefer highly rated venues)
- "More like this" suggestions based on visit history
- Exclude poorly rated venues from surprise mode
- "It's been a while" reminders for favorite venues

### v2.0 - Expanded Coverage
- Add Mountain View Voice, Los Altos Town Crier scrapers
- Support multiple Peninsula zip codes (94022-94305 range)
- Eventbrite API integration for time-specific events
- User-contributed venues (manual entry)

### v3.0 - Advanced Features
- Web dashboard (Flask/FastAPI frontend)
- Shared favorites (couples/friends sync)
- Photo scraping and display
- Export to PDF date night guide
- Mobile companion app

## References & Research

### Internal References

**DataManager Pattern:**
- `medical-radar/src/data_manager.py:14-136` - SQLite context manager, CRUD operations, query building

**Web Scraping Pattern:**
- `The_Ultimate_Curator/src/sources/feed_collector.py:60-109` - Retry logic, rate limiting, exponential backoff

**CLI Pattern:**
- `accessiq/accessiq/cli/predict.py:207-263` - argparse structure, multiple modes, help text

**Configuration:**
- `The_Ultimate_Curator/src/config/settings.py:1-66` - dotenv, path management, defaults

**Caching:**
- `The_Ultimate_Curator/src/sources/cache.py:14-120` - Time-based expiration, statistics tracking

**CLAUDE.md Requirements:**
- `/Users/casadejacobs/CLAUDE.md` - File organization, concurrent operations, git workflow

### External References

**Web Scraping:**
- [Beautiful Soup Documentation](https://www.crummy.com/software/BeautifulSoup/bs4/doc/)
- [Requests Library Best Practices](https://requests.readthedocs.io/en/latest/)

**Geocoding:**
- [Nominatim Usage Policy](https://operations.osmfoundation.org/policies/nominatim/)
- [Haversine Formula](https://en.wikipedia.org/wiki/Haversine_formula)

**CLI Design:**
- [Python argparse Tutorial](https://docs.python.org/3/howto/argparse.html)
- [Click vs argparse Comparison](https://realpython.com/comparing-python-command-line-parsing-libraries-argparse-docopt-click/)

**iCalendar:**
- [RFC 5545 (iCalendar Spec)](https://tools.ietf.org/html/rfc5545)
- [python-icalendar Library](https://icalendar.readthedocs.io/)

**SQLite:**
- [SQLite Best Practices](https://www.sqlite.org/pragma.html)
- [Python sqlite3 Tutorial](https://docs.python.org/3/library/sqlite3.html)

### Related Work

**Similar Projects:**
- [Yelp CLI](https://github.com/example/yelp-cli) - Inspiration for search interface
- [Eventbrite API Examples](https://www.eventbrite.com/platform/api) - Event data structure
- [Geocoding Libraries Comparison](https://geopandas.org/en/stable/) - Geopy, Nominatim, Google

## Verification Plan

### End-to-End Test Scenario

**Goal:** Verify complete user workflow from setup to calendar export

```bash
# 1. Initial Setup
$ python src/cli.py config init
> Enter your zip code: 94040
> Enter default search radius (miles): 15
> Configuration saved to ~/.config/datenight/config.yaml

# 2. First Data Refresh
$ python src/cli.py refresh
> Scraping Palo Alto Online...
> Fetched HTML (3.2s)
> Parsed 47 venues
> Geocoding 42 addresses (5 missing)...
> Geocoded 38 addresses (4 failed)
> Inserted 47 new venues
> Refresh complete! (2m 15s)

# 3. Search with Filters
$ python src/cli.py search --type dining --price 2 --radius 10
ID  Name                    Type     Price  Distance  Rating  City
1   Evvia Estiatorio       dining   $$     3.2 mi    -       Palo Alto
2   Scratch Restaurant     dining   $$     7.8 mi    -       Mountain View
3   The Table              dining   $$     5.1 mi    -       Los Altos
... (showing 10 of 23 results)

# 4. Random Surprise
$ python src/cli.py surprise --type activity
> 🎲 Surprise! Try this tonight:
>
> The Dish Trail at Stanford
> Type: activity (hiking)
> Distance: 4.2 miles from 94040
> Price: $ (free)
> Description: Scenic 3.7-mile loop trail with panoramic bay views...
> URL: https://www.almanacnews.com/news/2025/12/18/stanford-dish-trail-guide
>
> Add to favorites? [y/N]: y
> Added to favorites!

# 5. Add to Calendar
$ python src/cli.py calendar export 1 --date 2026-02-14 --time 19:00
> Exported to: datenight_the_dish_trail_2026-02-14.ics
> Import this file to your calendar app

# 6. Log Visit with Rating
$ python src/cli.py history log 1 --date 2026-02-14 --rating 5 --notes "Amazing sunset!"
> Logged visit to The Dish Trail (5★)

# 7. View History
$ python src/cli.py history list
Date        Venue                 Rating  Notes
2026-02-14  The Dish Trail       5★      Amazing sunset!

# 8. Check Statistics
$ python src/cli.py db stats
Venues: 47 total (47 active, 0 inactive)
Favorites: 1
History: 1 visit (avg rating: 5.0★)
Last refresh: 2026-01-31 16:45
Database size: 156 KB
```

**Success Criteria:**
- All commands execute without errors
- Data persists across CLI invocations
- Filters produce accurate results
- Calendar .ics file imports successfully
- Database remains consistent (no corruption)

### Manual Testing Checklist

- [ ] First-time setup wizard prompts for zip code
- [ ] Invalid zip code shows validation error
- [ ] Refresh scrapes ≥30 venues from Palo Alto Online
- [ ] Search with no filters returns all venues
- [ ] Search with --type filter returns only matching types
- [ ] Search with --price filter returns venues ≤ that price
- [ ] Search with --radius filter returns venues within radius
- [ ] Random mode never repeats same venue twice in a row
- [ ] Favorites add/remove works correctly
- [ ] History logging updates venue aggregate rating
- [ ] Calendar export .ics file contains venue details
- [ ] Error messages are user-friendly (not stack traces)
- [ ] --json flag outputs valid JSON
- [ ] --help text is clear and includes examples

---

## Summary

This plan outlines a 9-phase, 14-day implementation of a Peninsula date night CLI suggester for Los Altos (zip code 94024). The tool aggregates content from local blogs, YouTube influencers, and manual curation of Instagram/TikTok posts, storing them in SQLite with filtering, favorites, history tracking, and calendar export.

**Data Sources:**
- ✅ Palo Alto Online / Almanac (blog scraping)
- ✅ @feedmeimei YouTube channel (YouTube Data API v3)
- ✅ Top 5 Peninsula influencers (manual curation workflow)
  - @siliconvalley.foodies (141.9K)
  - @peninsulafoodist (Peninsula-exclusive)
  - @paloaltofoodie (13.9K)
  - @sophiaxwhatever (43.6K)
  - @bayarea.foodies (313.2K)

**Key Technical Decisions:**
- ✅ Python with argparse (following accessiq pattern)
- ✅ SQLite with DataManager pattern (from medical-radar)
- ✅ Web scraping with retry logic (from The Ultimate Curator)
- ✅ Zip code 94024 (Los Altos) for distance filtering
- ✅ YouTube Data API v3 for @feedmeimei (free tier)
- ✅ Manual curation workflow for Instagram/TikTok (no paid scraping)
- ✅ Manual data refresh (user-controlled)
- ✅ iCalendar export (no OAuth complexity)

**Next Steps:**
1. Create GitHub repository (user requested)
2. Review and approve this plan
3. Begin Phase 1 (Foundation) - database and CLI skeleton
4. Iterate through phases, committing after each sprint
5. Manual testing after Phase 9
6. v1.0 release

**Estimated Effort:** 14 days part-time (2-3 hours/day) or 5-6 days full-time
