# MongoDB Hands-On Engineering Labs

A structured, production-grade repository for learning, testing, and mastering **MongoDB Replica Sets** and **Sharded Clusters** using Docker.

---

## 📁 Repository Structure

```
db-sharding/
├── README.md                          # Master Project Overview & Quick Reference
│
├── docs/                              # Global Concepts & Architecture Theory
│   └── mongodb/
│       ├── mongodb-basics.md          # Documents, BSON, Collections & Indexes
│       ├── replica-sets.md            # HA, Oplog, Elections, Read/Write Concerns
│       ├── sharding.md                # Core Sharding Mechanics, Chunks & Cheat Sheet
│       └── troubleshooting.md         # Common Setup Errors & Debugging Solutions
│
├── mongodb/
│   ├── mongodb-replica-lab/           # Standalone 3-Node Replica Set Lab
│   │   ├── docker-compose.yml         # 3-Node mongo cluster (mongo1, mongo2, mongo3)
│   │   ├── README.md                  # Lab Guide & Failover Experiments
│   │   ├── data/                      # Data directory
│   │   └── scripts/
│   │       ├── init-replica.js        # Replica set initialization script
│   │       ├── test-failover.js       # Majority write & election verification script
│   │       └── cleanup.sh             # Environment reset script
│   │
│   └── mongodb-sharding-lab/          # 8-Container Sharded Cluster Lab
│       ├── docker-compose.yml         # 2 Shards (3 nodes each) + Config RS + Mongos
│       ├── README.md                  # Sharding Lab Guide & Fast-Start Commands
│       ├── data/                      # Data directory
│       ├── docs/
│       │   ├── architecture.md        # Topology & routing data flow
│       │   ├── replication.md         # Replication within shards
│       │   └── sharding.md            # Chunk splitting, migration & scatter-gather
│       └── scripts/
│           ├── init-config-server.js  # Config Server replica set initialization
│           ├── init-shards.js         # Shard replica sets initialization
│           ├── add-shards.js          # Add shards to cluster via mongos
│           ├── enable-sharding.js     # Enable DB & collection sharding on orderId
│           └── seed-data.js           # Bulk insert 100,000 order documents
│
└── PostgreSQL/
    └── PostgreSQL-replica-lab/        # 3-Node Streaming Replication Lab
        ├── docker-compose.yml         # 1 Primary (postgres1) + 2 Standbys (postgres2, postgres3)
        ├── .env                       # Environment variables (ports, users, passwords)
        ├── .env.example               # Example environment template
        ├── init/
        │   └── 01-replication.sh      # Creates replication role & updates pg_hba.conf
        └── scripts/
            ├── standby.sh             # Runs pg_basebackup & starts standby via gosu
            └── seed.sh                # Seeds test rows on primary & verifies on standbys
```

---

## 🧠 The Sharding Mental Model

Keep this diagram in mind when reasoning about MongoDB distributed queries:

```
                    Application / Client
                             |
                             v
                          mongos (Query Router)
                             |
                    Shard Key: { orderId: 1 }
                             |
                             v
                           Chunk
                        /          \
                       /            \
                      v              v
                 shard1RS        shard2RS
                    |                |
                  P S S            P S S
```

1. **Shard Key** determines the chunk routing boundaries.
2. **Chunk** is a range of data assigned to a specific shard.
3. **Shard** is an independent Replica Set (Primary + Secondaries).
4. **Replica Set** guarantees high availability, data redundancy, and automatic failover.

---

## ⚡ Fast-Start Cheat Sheet

### 1. Connect to Router

```bash
docker exec -it mongos mongosh
```

### 2. Enable Sharding & Shard Collection

```javascript
use ecommerce
sh.enableSharding("ecommerce")
db.orders.createIndex({ orderId: 1 })
sh.shardCollection("ecommerce.orders", { orderId: 1 })
```

### 3. Check Distribution & Chunks

```javascript
db.orders.getShardDistribution();
sh.status();
```

### 4. Split & Move Chunks Manually

```javascript
// Split chunk at orderId = 50000
sh.splitAt("ecommerce.orders", { orderId: 50000 });

// Move upper half to shard1RS
sh.moveChunk("ecommerce.orders", { orderId: 50000 }, "shard1RS");
```

---

## 📚 Documentation Index

- [**MongoDB Basics**](docs/mongodb/mongodb-basics.md)
- [**Replica Sets Deep-Dive**](docs/mongodb/replica-sets.md)
- [**Sharding Guide & Cheat Sheet**](docs/mongodb/sharding.md)
- [**Troubleshooting & Error Resolutions**](docs/mongodb/troubleshooting.md)
- [**Sharding Lab Architecture**](mongodb/mongodb-sharding-lab/docs/architecture.md)

---

# 🐘 PostgreSQL Hands-On Engineering Labs

A structured lab for learning and testing **PostgreSQL 18 Streaming Replication** (1 Primary + 2 Hot Standbys) using Docker.

---

## 📁 PostgreSQL Repository Structure

```
PostgreSQL/
└── PostgreSQL-replica-lab/            # 3-Node Streaming Replication Lab
    ├── docker-compose.yml             # 1 Primary (postgres1) + 2 Standbys (postgres2, postgres3)
    ├── .env                           # Environment variables (ports, users, passwords)
    ├── .env.example                   # Example environment template
    ├── init/
    │   └── 01-replication.sh          # Creates replication role & updates pg_hba.conf on primary
    └── scripts/
        ├── standby.sh                 # Runs pg_basebackup, configures standby, starts postgres via gosu
        └── seed.sh                    # Seeds test rows on primary & verifies on both standbys
```

---

## 🧠 Streaming Replication Mental Model

```
                 Application / Client
                    /            \
            (Writes/Reads)    (Read-Only)
                  /                \
                 v                  v
            postgres1          postgres2 / postgres3
            (Primary)          (Hot Standbys)
            port 5432          ports 5433 / 5434
                 |                  ^
                 |   WAL Streaming  |
                 +------------------+
               (replicator + *_slot)
```

1. **Primary (`postgres1`):** Runs with `wal_level=replica`, `max_wal_senders=10`, `max_replication_slots=10`, `wal_keep_size=256MB`, and `synchronous_standby_names=postgres2`. On first boot, `init/01-replication.sh` creates the `replicator` role and adds `scram-sha-256` replication access to `pg_hba.conf`.
2. **Standbys (`postgres2`, `postgres3`):** Wait for `postgres1` to be healthy, run `pg_basebackup -R -C -S "${HOSTNAME}_slot"` when `$PGDATA/PG_VERSION` is absent, set `application_name=${HOSTNAME}` in `postgresql.auto.conf`, fix ownership on `/var/lib/postgresql`, and start PostgreSQL as the `postgres` user via `gosu`.
3. **Synchronous vs. Asynchronous:** `postgres2` is configured as the synchronous standby (`sync`), while `postgres3` streams asynchronously (`async`).
4. **Replication Slots:** Each standby uses its own physical replication slot (`postgres2_slot`, `postgres3_slot`) so the primary retains WAL segments until standbys receive them.

---

## ⚡ PostgreSQL Fast-Start Cheat Sheet

### 1. Start the Cluster

```bash
cd PostgreSQL/PostgreSQL-replica-lab
cp .env.example .env   # if not already created
docker compose up -d
```

### 2. Reset Volumes & Re-Initialize Cleanly

```bash
docker compose down -v && docker compose up -d
```

### 3. Check Replication Status on Primary

```bash
docker exec -it postgres1 psql -U postgres -c "SELECT client_addr, state, sync_state FROM pg_stat_replication;"
```

### 4. Seed Data & Verify Replication

```bash
./scripts/seed.sh
```

### 5. Verify Standby Read-Only Mode

```bash
docker exec -it postgres2 psql -U postgres -c "SELECT pg_is_in_recovery();"
docker exec -it postgres3 psql -U postgres -c "SELECT pg_is_in_recovery();"
```
