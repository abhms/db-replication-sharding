#!/bin/bash
set -e

echo "Waiting for primary PostgreSQL..."

until pg_isready -h postgres1 -p 5432; do
    sleep 2
done

echo "Primary is ready."

if [ ! -s "$PGDATA/PG_VERSION" ]; then

    echo "Taking base backup from primary..."

    export PGPASSWORD="$REPLICATION_PASSWORD"

    pg_basebackup \
        -h postgres1 \
        -p 5432 \
        -U "$REPLICATION_USER" \
        -D "$PGDATA" \
        -Fp \
        -Xs \
        -P \
        -R \
        -C \
        -S "${HOSTNAME}_slot"

    unset PGPASSWORD

    sed -i "s/primary_conninfo = '/primary_conninfo = 'application_name=${HOSTNAME} /" "$PGDATA/postgresql.auto.conf"

    echo "Base backup completed."

fi

echo "Starting standby PostgreSQL..."

chown -R postgres:postgres /var/lib/postgresql
chmod 700 "$PGDATA"
exec gosu postgres postgres