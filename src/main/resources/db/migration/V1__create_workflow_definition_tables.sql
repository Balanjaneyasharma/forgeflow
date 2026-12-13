
-- ============================================================
-- ForgeFlow
-- V1: Create Workflow Definition Tables
-- PostgreSQL
-- ============================================================


-- ============================================================
-- 1. Workflow Definition
-- ============================================================

CREATE TABLE workflow_definition
(
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    organization_id UUID NOT NULL,

    name VARCHAR(150) NOT NULL,
    description TEXT,

    -- 1 = ACTIVE, 2 = ARCHIVED
    status INT NOT NULL DEFAULT 1,

    created_by_user_id UUID,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT uq_workflow_definition_org_name
        UNIQUE (organization_id, name),

    CONSTRAINT chk_workflow_definition_status
        CHECK (status IN (1, 2))
);


-- ============================================================
-- 2. Workflow Definition Version
-- ============================================================

CREATE TABLE workflow_definition_version
(
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    workflow_definition_id UUID NOT NULL,

    version INT NOT NULL,

    -- 1 = DRAFT, 2 = PUBLISHED
    status INT NOT NULL DEFAULT 1,

    workflow_config JSONB NOT NULL DEFAULT '{}'::JSONB,

    created_by_user_id UUID,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    published_at TIMESTAMPTZ,

    CONSTRAINT fk_workflow_version_definition
        FOREIGN KEY (workflow_definition_id)
        REFERENCES workflow_definition(id)
        ON DELETE CASCADE,

    CONSTRAINT uq_workflow_definition_version
        UNIQUE (workflow_definition_id, version),

    CONSTRAINT chk_workflow_version_number
        CHECK (version > 0),

    CONSTRAINT chk_workflow_version_status
        CHECK (status IN (1, 2)),

    CONSTRAINT chk_workflow_config_object
        CHECK (jsonb_typeof(workflow_config) = 'object')
);


-- ============================================================
-- 3. Workflow Task Definition
-- ============================================================

CREATE TABLE workflow_task_definition
(
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    workflow_definition_version_id UUID NOT NULL,

    task_name VARCHAR(150) NOT NULL,
    task_type VARCHAR(150) NOT NULL,

    task_config JSONB NOT NULL DEFAULT '{}'::JSONB,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_task_definition_version
        FOREIGN KEY (workflow_definition_version_id)
        REFERENCES workflow_definition_version(id)
        ON DELETE CASCADE,

    CONSTRAINT uq_workflow_version_task_name
        UNIQUE (workflow_definition_version_id, task_name),

    -- Required for composite foreign keys in dependency table
    CONSTRAINT uq_task_id_version
        UNIQUE (id, workflow_definition_version_id),

    CONSTRAINT chk_task_config_object
        CHECK (jsonb_typeof(task_config) = 'object')
);


-- ============================================================
-- 4. Workflow Task Dependency
-- ============================================================

CREATE TABLE workflow_task_dependency
(
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    workflow_definition_version_id UUID NOT NULL,

    task_definition_id UUID NOT NULL,
    depends_on_task_definition_id UUID NOT NULL,

    CONSTRAINT fk_dependency_task
        FOREIGN KEY (task_definition_id, workflow_definition_version_id)
        REFERENCES workflow_task_definition(id, workflow_definition_version_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_dependency_prerequisite
        FOREIGN KEY (depends_on_task_definition_id, workflow_definition_version_id)
        REFERENCES workflow_task_definition(id, workflow_definition_version_id)
        ON DELETE CASCADE,

    CONSTRAINT uq_task_dependency
        UNIQUE (task_definition_id, depends_on_task_definition_id),

    CONSTRAINT chk_task_not_dependent_on_itself
        CHECK (task_definition_id <> depends_on_task_definition_id)
);


-- ============================================================
-- 5. Indexes
-- ============================================================

-- Workflow definitions belonging to an organization.
-- The UNIQUE constraint on (organization_id, name) already
-- creates an index for organization-based lookups.


-- Workflow versions are already indexed by the UNIQUE
-- constraint on (workflow_definition_id, version).


-- Find tasks belonging to a workflow version.
-- The UNIQUE constraint on (workflow_definition_version_id,
-- task_name) already creates an index for this lookup.


-- Find dependencies where a task is the prerequisite.
CREATE INDEX idx_workflow_task_dependency_prerequisite
    ON workflow_task_dependency (depends_on_task_definition_id);


-- ============================================================
-- End of V1
-- ============================================================
