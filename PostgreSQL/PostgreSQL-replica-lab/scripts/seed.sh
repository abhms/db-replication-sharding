#!/bin/bash
set -e

echo "Seeding data on primary (postgres1)..."

docker exec -i postgres1 psql -U postgres <<-EOSQL
    CREATE TABLE IF NOT EXISTS repl_test (
        id serial PRIMARY KEY,
        msg text NOT NULL,
        created_at timestamptz DEFAULT now()
    );

    INSERT INTO repl_test (msg) VALUES
        ('row 1 from primary'),
        ('row 2 from primary'),
        ('row 3 from primary');
EOSQL

echo "Verifying on standby 1 (postgres2)..."
docker exec -i postgres2 psql -U postgres -c "SELECT * FROM repl_test ORDER BY id;"

echo "Verifying on standby 2 (postgres3)..."
docker exec -i postgres3 psql -U postgres -c "SELECT * FROM repl_test ORDER BY id;"
