"""
Pytest configuration and fixtures for Peninsula Date Night CLI tests
"""
import pytest
import sqlite3
from pathlib import Path
import tempfile
import shutil


@pytest.fixture
def temp_db():
    """
    Create a temporary test database.

    Yields the path to a temporary SQLite database file.
    Database is automatically cleaned up after test.
    """
    # Create temp directory
    temp_dir = tempfile.mkdtemp()
    db_path = Path(temp_dir) / "test_datenight.db"

    # Initialize schema
    schema_path = Path(__file__).parent.parent / "docs" / "SCHEMA.sql"
    conn = sqlite3.connect(db_path)
    with open(schema_path) as f:
        conn.executescript(f.read())
    conn.close()

    yield str(db_path)

    # Cleanup
    shutil.rmtree(temp_dir)


@pytest.fixture
def sample_venues():
    """
    Sample venue data for testing.

    Returns a list of venue dictionaries.
    """
    return [
        {
            'name': 'Evvia Estiatorio',
            'type': 'dining',
            'category': 'greek',
            'price_level': 3,
            'description': 'Upscale Greek restaurant',
            'address': '420 Emerson St',
            'city': 'Palo Alto',
            'zip_code': '94301',
            'latitude': 37.4449,
            'longitude': -122.1639,
            'url': 'https://example.com/evvia',
            'source_name': 'test',
        },
        {
            'name': 'The Dish Trail',
            'type': 'activity',
            'category': 'hiking',
            'price_level': 1,
            'description': 'Scenic hiking trail',
            'address': 'Stanford Ave',
            'city': 'Stanford',
            'zip_code': '94305',
            'latitude': 37.4015,
            'longitude': -122.1775,
            'url': 'https://example.com/dish',
            'source_name': 'test',
        },
    ]


@pytest.fixture
def mock_html_response():
    """
    Mock HTML response for scraper testing.

    Returns a simple HTML page structure.
    """
    return """
    <html>
        <body>
            <article class="post">
                <h2 class="entry-title">
                    <a href="https://example.com/venue1">Test Venue</a>
                </h2>
                <div class="entry-content">
                    <p>Great restaurant in Palo Alto</p>
                    <p>Address: 123 Main St, Palo Alto, CA</p>
                    <p>Price: $$</p>
                </div>
            </article>
        </body>
    </html>
    """
