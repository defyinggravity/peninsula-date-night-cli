#!/usr/bin/env python3
"""
Initialize the Peninsula Date Night CLI database.

This script creates a new SQLite database with the schema
defined in docs/SCHEMA.sql.
"""
import sqlite3
import sys
from pathlib import Path


def init_database(db_path: str = "data/datenight.db"):
    """
    Initialize database with schema.

    Args:
        db_path: Path to SQLite database file

    Returns:
        True if successful, False otherwise
    """
    try:
        # Ensure data directory exists
        db_file = Path(db_path)
        db_file.parent.mkdir(parents=True, exist_ok=True)

        # Check if database already exists
        if db_file.exists():
            response = input(f"Database already exists at {db_path}. Overwrite? [y/N]: ")
            if response.lower() != 'y':
                print("Cancelled.")
                return False
            db_file.unlink()

        # Read schema
        schema_path = Path(__file__).parent.parent / "docs" / "SCHEMA.sql"
        if not schema_path.exists():
            print(f"Error: Schema file not found at {schema_path}")
            return False

        with open(schema_path) as f:
            schema = f.read()

        # Create database
        conn = sqlite3.connect(db_path)
        conn.executescript(schema)
        conn.commit()
        conn.close()

        print(f"✓ Database initialized successfully at {db_path}")
        print("\nNext steps:")
        print("  1. Copy .env.example to .env and configure")
        print("  2. Run: datenight config init")
        print("  3. Run: datenight refresh")

        return True

    except Exception as e:
        print(f"Error initializing database: {e}")
        return False


if __name__ == '__main__':
    db_path = sys.argv[1] if len(sys.argv) > 1 else "data/datenight.db"
    success = init_database(db_path)
    sys.exit(0 if success else 1)
