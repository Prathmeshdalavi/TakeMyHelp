-- A worker's agreement to be seen on the map by the customer they are travelling to. Separate from the
-- location disclosure for job offers, which does not cover customers. Withdrawn rows are kept as the record.
CREATE TABLE location_sharing_consents (
    id           bigint      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    expert_id    uuid        NOT NULL REFERENCES experts (user_id) ON DELETE CASCADE,
    version      varchar(20) NOT NULL,
    accepted_at  timestamptz NOT NULL DEFAULT now(),
    withdrawn_at timestamptz CHECK (withdrawn_at >= accepted_at)
);
CREATE UNIQUE INDEX uq_location_sharing_open ON location_sharing_consents (expert_id) WHERE withdrawn_at IS NULL;
CREATE INDEX ix_location_sharing_expert ON location_sharing_consents (expert_id);
