-- ============================================================
-- 1. Workflow Execution
-- Represents one actual execution of a workflow version.
-- ============================================================

CREATE TABLE workflow_execution
(
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    workflow_definition_version_id UUID NOT NULL,

    business_reference VARCHAR(150),
    idempotency_key VARCHAR(150),

    status INT NOT NULL DEFAULT 1,

    input_data JSONB NOT NULL DEFAULT '{}'::JSONB,
    output_data JSONB,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    started_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_workflow_execution_version
        FOREIGN KEY (workflow_definition_version_id)
        REFERENCES workflow_definition_version(id),

    CONSTRAINT uq_workflow_execution_id_version
        UNIQUE (id, workflow_definition_version_id),

    CONSTRAINT uq_workflow_execution_idempotency
        UNIQUE (workflow_definition_version_id, idempotency_key),

    CONSTRAINT ck_workflow_execution_status
        CHECK (status IN (1, 2, 3, 4, 5, 6, 7)),

    CONSTRAINT ck_workflow_execution_input_object
        CHECK (jsonb_typeof(input_data) = 'object'),

    CONSTRAINT ck_workflow_execution_output_object
        CHECK (
            output_data IS NULL
            OR jsonb_typeof(output_data) = 'object'
        )
);


-- ============================================================
-- 2. Task Execution
-- Represents one task within a workflow execution.
-- ============================================================

CREATE TABLE task_execution
(
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    workflow_execution_id UUID NOT NULL,
    workflow_definition_version_id UUID NOT NULL,
    task_definition_id UUID NOT NULL,

    status INT NOT NULL DEFAULT 1,

    input_data JSONB NOT NULL DEFAULT '{}'::JSONB,
    output_data JSONB,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    started_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_task_execution_workflow
        FOREIGN KEY (workflow_execution_id, workflow_definition_version_id)
        REFERENCES workflow_execution(id, workflow_definition_version_id),

    CONSTRAINT fk_task_execution_definition
        FOREIGN KEY (task_definition_id, workflow_definition_version_id)
        REFERENCES workflow_task_definition(id, workflow_definition_version_id),

    CONSTRAINT uq_task_execution_workflow_task
        UNIQUE (workflow_execution_id, task_definition_id),

    CONSTRAINT ck_task_execution_status
        CHECK (status IN (1, 2, 3, 4, 5, 6, 7, 8, 9, 10)),

    CONSTRAINT ck_task_execution_input_object
        CHECK (jsonb_typeof(input_data) = 'object'),

    CONSTRAINT ck_task_execution_output_object
        CHECK (
            output_data IS NULL
            OR jsonb_typeof(output_data) = 'object'
        )
);


-- ============================================================
-- 3. Task Attempt
-- Represents an individual attempt to execute a task.
-- ============================================================

CREATE TABLE task_attempt
(
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    task_execution_id UUID NOT NULL,

    attempt_number INT NOT NULL,

    status INT NOT NULL DEFAULT 1,

    worker_id VARCHAR(150),

    input_data JSONB NOT NULL DEFAULT '{}'::JSONB,
    output_data JSONB,

    error_code VARCHAR(100),
    error_message TEXT,

    lease_version BIGINT NOT NULL DEFAULT 0,

    started_at TIMESTAMPTZ,
    heartbeat_at TIMESTAMPTZ,
    lease_expires_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_task_attempt_execution
        FOREIGN KEY (task_execution_id)
        REFERENCES task_execution(id),

    CONSTRAINT uq_task_attempt_number
        UNIQUE (task_execution_id, attempt_number),

    CONSTRAINT ck_task_attempt_number
        CHECK (attempt_number > 0),

    CONSTRAINT ck_task_attempt_status
        CHECK (status IN (1, 2, 3, 4, 5, 6)),

    CONSTRAINT ck_task_attempt_lease_version
        CHECK (lease_version >= 0),

    CONSTRAINT ck_task_attempt_input_object
        CHECK (jsonb_typeof(input_data) = 'object'),

    CONSTRAINT ck_task_attempt_output_object
        CHECK (
            output_data IS NULL
            OR jsonb_typeof(output_data) = 'object'
        )
);


-- ============================================================
-- 4. Workflow Event
-- Stores workflow execution history and state transitions.
-- ============================================================

CREATE TABLE workflow_event
(
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    workflow_execution_id UUID NOT NULL,
    task_execution_id UUID,

    event_type VARCHAR(100) NOT NULL,
    event_data JSONB NOT NULL DEFAULT '{}'::JSONB,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_workflow_event_execution
        FOREIGN KEY (workflow_execution_id)
        REFERENCES workflow_execution(id),

    CONSTRAINT fk_workflow_event_task_execution
        FOREIGN KEY (task_execution_id)
        REFERENCES task_execution(id)
        ON DELETE SET NULL,

    CONSTRAINT ck_workflow_event_data_object
        CHECK (jsonb_typeof(event_data) = 'object')
);


-- ============================================================
-- 5. Indexes
-- ============================================================

-- Workflow execution lookup
CREATE INDEX idx_workflow_execution_business_reference
    ON workflow_execution(business_reference)
    WHERE business_reference IS NOT NULL;

CREATE INDEX idx_workflow_execution_created_at
    ON workflow_execution(created_at DESC);


-- Task execution lookup
CREATE INDEX idx_task_execution_workflow_status
    ON task_execution(workflow_execution_id, status);


-- Task attempt lookup and recovery
CREATE INDEX idx_task_attempt_execution
    ON task_attempt(task_execution_id, attempt_number DESC);

CREATE INDEX idx_task_attempt_lease_expiry
    ON task_attempt(lease_expires_at)
    WHERE status = 1
      AND lease_expires_at IS NOT NULL;


-- Workflow event history
CREATE INDEX idx_workflow_event_execution_created
    ON workflow_event(workflow_execution_id, created_at);
