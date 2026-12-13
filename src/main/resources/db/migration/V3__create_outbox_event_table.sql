-- ============================================================
-- V3: Create Outbox Event Table
-- ============================================================

CREATE TABLE outbox_event
(
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    aggregatetype VARCHAR(255) NOT NULL,
    aggregateid VARCHAR(255) NOT NULL,

    type VARCHAR(255) NOT NULL,

    payload JSONB NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    -- Ensure required text values are not empty
    CONSTRAINT chk_outbox_event_aggregatetype
        CHECK (BTRIM(aggregatetype) <> ''),

    CONSTRAINT chk_outbox_event_aggregateid
        CHECK (BTRIM(aggregateid) <> ''),

    CONSTRAINT chk_outbox_event_type
        CHECK (BTRIM(type) <> ''),

    -- Event payload must be a JSON object
    CONSTRAINT chk_outbox_event_payload
        CHECK (JSONB_TYPEOF(payload) = 'object')
);
