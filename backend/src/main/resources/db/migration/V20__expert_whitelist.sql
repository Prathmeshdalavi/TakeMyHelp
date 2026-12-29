-- Numbers the office has approved for worker sign-up. A number that is not here, and does not already
-- belong to an expert, cannot register in the worker app.
CREATE TABLE expert_whitelist (
    phone_e164 varchar(16)  PRIMARY KEY CHECK (phone_e164 ~ '^\+91[6-9][0-9]{9}$'),
    name       varchar(60),
    note       varchar(200),
    added_by   uuid         REFERENCES users (id),
    created_at timestamptz  NOT NULL DEFAULT now(),
    used_at    timestamptz
);
