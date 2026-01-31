# Contributing to Peninsula Date Night CLI

Thank you for your interest in contributing! This project is in active development.

## Development Setup

### Prerequisites

- Python 3.9 or higher
- Git
- YouTube Data API key (optional, for influencer features)

### Initial Setup

```bash
# Clone the repository
git clone https://github.com/defyinggravity/peninsula-date-night-cli.git
cd peninsula-date-night-cli

# Create virtual environment
python3 -m venv venv
source venv/bin/activate  # On Windows: venv\Scripts\activate

# Install dependencies
pip install -r requirements.txt

# Install in development mode
pip install -e .

# Copy environment template
cp .env.example .env
# Edit .env with your configuration

# Initialize database
python scripts/init_db.py
```

### Running Tests

```bash
# Run all tests
pytest

# Run with coverage
pytest --cov=src --cov-report=html

# Run specific test file
pytest tests/unit/test_date_manager.py -v
```

### Code Style

This project follows Python best practices:

- **Black** for code formatting: `black src/ tests/`
- **Flake8** for linting: `flake8 src/ tests/`
- **Type hints** with mypy: `mypy src/`
- **Docstrings** for all public functions (Google style)

### File Organization (CRITICAL)

From CLAUDE.md - these rules are **mandatory**:

1. ✅ **NEVER save files to root** - Use `/src`, `/tests`, `/docs`, `/scripts`
2. ✅ **Files under 500 lines** - Break into modules if exceeding
3. ✅ **Concurrent operations** - Batch related operations
4. ✅ **Commit after major features** - Clear git history

## Implementation Plan

See [docs/plans/2026-01-31-feat-peninsula-date-night-cli-plan.md](docs/plans/2026-01-31-feat-peninsula-date-night-cli-plan.md) for the complete 14-day implementation plan.

### Current Phase

🚧 **Phase 1: Foundation** (Days 1-2)
- Database schema and DataManager
- Basic CLI skeleton
- Unit tests

### Priority Areas

1. **Phase 1 (Current)**: Database + CLI foundation
2. **Phase 2**: Web scraping engine (Palo Alto Online)
3. **Phase 3**: Search and filtering
4. **Phase 7**: YouTube API + manual curation

## Pull Request Process

1. **Fork and branch**: Create a feature branch from `main`
2. **Follow conventions**: Use existing patterns (DataManager, BaseScraper)
3. **Write tests**: Maintain 80%+ coverage
4. **Update docs**: Document new features in README
5. **Run checks**: `black`, `flake8`, `mypy`, `pytest`
6. **Commit message**: Follow conventional commits format

Example:
```
feat: Add Almanac scraper with retry logic

- Implement AlmanacScraper following BaseScraper pattern
- Add exponential backoff for rate limiting
- Include HTML fixtures for testing
- Test coverage: 95%

Co-Authored-By: Your Name <email@example.com>
```

## Areas Needing Help

### High Priority
- [ ] Implement DataManager (Phase 1)
- [ ] Build Almanac scraper (Phase 2)
- [ ] Add geocoding with Nominatim (Phase 4)

### Medium Priority
- [ ] YouTube API integration (Phase 7)
- [ ] Manual curation workflow (Phase 7)
- [ ] Distance calculation optimization

### Low Priority
- [ ] Additional blog scrapers (Mountain View Voice, Los Altos Town Crier)
- [ ] Rich terminal output (colors, tables)
- [ ] Export to PDF guide

## Code Review Checklist

Before submitting a PR, ensure:

- [ ] All tests pass (`pytest`)
- [ ] Code is formatted (`black src/ tests/`)
- [ ] No linting errors (`flake8 src/ tests/`)
- [ ] Type hints pass (`mypy src/`)
- [ ] Files are under 500 lines
- [ ] Files are in correct directories (not root)
- [ ] Docstrings for public functions
- [ ] Updated relevant documentation

## Questions?

- Open an issue for bugs or feature requests
- Check [implementation plan](docs/plans/2026-01-31-feat-peninsula-date-night-cli-plan.md) for design decisions
- Review existing patterns in medical-radar, The Ultimate Curator projects

## License

By contributing, you agree that your contributions will be licensed under the MIT License (coming soon).
