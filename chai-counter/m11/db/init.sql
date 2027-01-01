CREATE TABLE IF NOT EXISTS orders (
    id         SERIAL PRIMARY KEY,
    tea        TEXT        NOT NULL,
    cups       INTEGER     NOT NULL CHECK (cups > 0),
    total      INTEGER     NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
