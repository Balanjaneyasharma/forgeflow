# ForgeFlow — Outbox CDC Setup

## Architecture

Neon PostgreSQL → Debezium PostgreSQL Connector → Outbox Event Router → Apache Kafka

PostgreSQL is the source of truth. Business-state changes and their corresponding outbox events must be written in the same database transaction. Debezium captures committed outbox inserts using PostgreSQL logical replication and publishes them to Kafka.

## Prerequisites

- Docker Desktop with Docker Compose
- Neon PostgreSQL with logical replication enabled
- A database role with the required replication and table access permissions

## Start local infrastructure

From the repository root:

```powershell
docker compose up -d
docker compose ps
```

Services:

| Service | Address |
|---|---|
| Kafka (container network) | kafka:9092 |
| Kafka (host) | localhost:29092 |
| Kafka Connect REST API | http://localhost:8083 |

Verify the PostgreSQL connector plugin:

```powershell
Invoke-RestMethod -Uri "http://localhost:8083/connector-plugins"
```

Confirm `io.debezium.connector.postgresql.PostgresConnector` is available.

## Configure Debezium

Create `config/debezium-connector.json` locally.

Use the following configuration, replacing the placeholders with your Neon connection details:

```json
{
  "name": "forgeflow-postgres-connector",
  "config": {
    "connector.class": "io.debezium.connector.postgresql.PostgresConnector",
    "tasks.max": "1",
    "database.hostname": "<NEON_DIRECT_ENDPOINT_HOST>",
    "database.port": "5432",
    "database.user": "<DATABASE_ROLE>",
    "database.password": "<DATABASE_PASSWORD>",
    "database.dbname": "<DATABASE_NAME>",
    "database.sslmode": "require",
    "topic.prefix": "forgeflow",
    "plugin.name": "pgoutput",
    "slot.name": "forgeflow_slot",
    "publication.name": "forgeflow_publication",
    "publication.autocreate.mode": "filtered",
    "schema.include.list": "public",
    "table.include.list": "public.outbox_event",
    "snapshot.mode": "no_data",
    "transforms": "outbox",
    "transforms.outbox.type": "io.debezium.transforms.outbox.EventRouter",
    "transforms.outbox.table.field.event.id": "id",
    "transforms.outbox.table.field.event.key": "aggregateid",
    "transforms.outbox.table.field.event.type": "type",
    "transforms.outbox.table.field.event.payload": "payload",
    "transforms.outbox.route.by.field": "aggregatetype",
    "transforms.outbox.route.topic.replacement": "${routedByValue}",
    "heartbeat.interval.ms": "10000"
  }
}
```

**Important:** Use the Neon direct endpoint, not the pooled endpoint, for logical replication.

Register the connector:

```powershell
$config = Get-Content -Raw ".\config\debezium-connector.json"

Invoke-RestMethod `
    -Uri "http://localhost:8083/connectors" `
    -Method Post `
    -ContentType "application/json" `
    -Body $config
```

Check connector status:

```powershell
Invoke-RestMethod `
    -Uri "http://localhost:8083/connectors/forgeflow-postgres-connector/status" `
    -Method Get
```

Both connector and task should report `RUNNING`.

## Verify event delivery

Insert test events into Neon:

```sql
INSERT INTO public.outbox_event
    (aggregatetype, aggregateid, type, payload)
VALUES
(
    'workflow_execution',
    gen_random_uuid()::VARCHAR,
    'WORKFLOW_CREATED',
    '{"message":"Workflow created","source":"ForgeFlow"}'::JSONB
),
(
    'task_execution',
    gen_random_uuid()::VARCHAR,
    'TASK_SCHEDULED',
    '{"message":"Task scheduled","source":"ForgeFlow"}'::JSONB
);
```

List Kafka topics:

```powershell
docker exec forgeflow-kafka /opt/kafka/bin/kafka-topics.sh --bootstrap-server kafka:9092 --list
```

The events should be routed to separate topics based on `aggregatetype`:

- `workflow_execution`
- `task_execution`

Verify message keys and values:

```powershell
docker exec forgeflow-kafka /opt/kafka/bin/kafka-console-consumer.sh --bootstrap-server kafka:9092 --topic workflow_execution --from-beginning --max-messages 1 --property print.key=true
```

The Kafka key should contain the outbox event's `aggregateid`.

The value uses the Kafka Connect JSON converter and may contain a `schema` / `payload` envelope.

## Verify connector recovery

Restart Kafka Connect:

```powershell
docker restart forgeflow-kafka-connect
```

Check the connector status again. Once both connector and task return to `RUNNING`, insert another outbox event and verify that it reaches Kafka.

## Important notes

- `snapshot.mode=no_data` means existing rows are not initially snapshotted.
- The Outbox Event Router uses `id`, `aggregateid`, `aggregatetype`, `type`, and `payload`.
- Do not map the current `created_at TIMESTAMPTZ` column to the router timestamp field; it does not have the required Kafka Connect `INT64` representation.
- The current single-broker Kafka configuration is for local development, not production.
- Never commit the local connector JSON or real database credentials.
- Production deployments should use a dedicated least-privilege replication role and secure secret management.

## Validation completed

- PostgreSQL Debezium connector plugin loaded successfully.
- Connector and task reached `RUNNING`.
- Neon outbox events delivered to Kafka.
- Multiple aggregate types routed to separate topics.
- Kafka message keys correctly used `aggregateid`.
- Event payloads preserved.
- Connector restart and post-restart event delivery verified.

These tests validate the initial local CDC integration, not production high availability or production readiness.