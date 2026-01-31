# Peninsula Date Night CLI

🌉 Discover unique date night activities in the Peninsula (Los Altos, Mountain View, Palo Alto) with a simple command-line tool.

## Overview

A Python CLI that aggregates date night ideas from local blogs and Peninsula influencers, helping you find cooking classes, live music venues, escape rooms, unique dining, and more.

**Location:** Los Altos (94024)

## Features

- 🔍 **Smart Search**: Filter by activity type, price range ($-$$$$), and distance
- 🎲 **I'm Feeling Lucky**: Random suggestion when you can't decide
- ⭐ **Favorites**: Save your favorite spots for easy access
- 📝 **History**: Track where you've been and rate your experiences
- 📅 **Calendar Export**: Export venues to your calendar (.ics format)
- 🌍 **Distance Filtering**: Based on your zip code (straight-line distance)

## Data Sources

- **Palo Alto Online / Almanac** (blog scraping)
- **@feedmeimei YouTube** (YouTube Data API v3)
- **Top Peninsula Influencers** (manual curation)
  - @siliconvalley.foodies (141.9K)
  - @peninsulafoodist (Peninsula-exclusive)
  - @paloaltofoodie (13.9K)
  - @sophiaxwhatever (43.6K)
  - @bayarea.foodies (313.2K)

## Quick Start

```bash
# Installation (coming soon)
pip install datenight-cli

# First-time setup
datenight config init
> Enter your zip code: 94024
> Enter default search radius (miles): 15

# Refresh data from sources
datenight refresh

# Search for date ideas
datenight search --type dining --price 2 --radius 10

# I'm feeling lucky!
datenight lucky --type activity

# Save a favorite
datenight favorites add 1

# Log a visit
datenight history log 1 --date 2026-02-14 --rating 5
```

## Tech Stack

- **Python 3.9+**
- **SQLite** (local database)
- **argparse** (CLI interface)
- **requests + BeautifulSoup4** (web scraping)
- **YouTube Data API v3** (influencer content)
- **Nominatim** (geocoding, free)

## Development Status

🚧 **In Development** - See [Implementation Plan](docs/plans/2026-01-31-feat-peninsula-date-night-cli-plan.md) for details

**Timeline:** 9 phases, 14 days (estimated)

### Implementation Phases

1. ✅ Planning Complete
2. ⏳ Foundation (Database + CLI skeleton)
3. ⏳ Scraping Engine
4. ⏳ Search & Filtering
5. ⏳ Geocoding Integration
6. ⏳ Favorites & History
7. ⏳ Random Mode & Calendar
8. ⏳ YouTube API & Manual Curation
9. ⏳ Config Management & Polish
10. ⏳ Testing & Deployment

## Documentation

- [Implementation Plan](docs/plans/2026-01-31-feat-peninsula-date-night-cli-plan.md) - Comprehensive 14-day development plan
- [Influencer Research](docs/plans/moonlit-wishing-hejlsberg-agent-a0dc602.md) - Top Peninsula influencers and data collection strategy

## Contributing

Contributions welcome! This project is in active development. See the [implementation plan](docs/plans/2026-01-31-feat-peninsula-date-night-cli-plan.md) for current priorities.

## License

MIT License (coming soon)

## Acknowledgments

Built following established patterns from:
- DataManager pattern (medical-radar)
- Web scraping with retry logic (The Ultimate Curator)
- CLI structure (accessiq)

---

**Built with ❤️ for the Peninsula community**
