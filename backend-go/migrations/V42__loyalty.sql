-- Per-venue loyalty (bonus) programs.
--
-- Each venue runs and funds its own program; the platform only provides the engine:
-- it stores the rules, keeps every client's balance per venue, and records every movement
-- in an append-only ledger. A bonus spent on an order lowers what the client pays and,
-- in settlement, what the venue receives (orders.bonus_spent). The platform pays nothing.

-- One program per venue. Absent row = the venue has no program.
CREATE TABLE loyalty_programs (
    restaurant_id          UUID PRIMARY KEY REFERENCES restaurants(id) ON DELETE CASCADE,
    -- false = no new accruals. Balances already earned stay spendable under the last rules,
    -- so a venue cannot wipe out clients' bonuses by switching the program off.
    enabled                BOOLEAN       NOT NULL DEFAULT FALSE,
    -- Platform limits a venue cannot go outside of.
    accrual_percent        NUMERIC(5, 2) NOT NULL CHECK (accrual_percent >= 0 AND accrual_percent <= 30),
    max_redeem_percent     NUMERIC(5, 2) NOT NULL CHECK (max_redeem_percent >= 0 AND max_redeem_percent <= 100),
    -- Balance burns after this many days without an order at the venue (any order extends it).
    inactivity_expiry_days INTEGER       NOT NULL CHECK (inactivity_expiry_days BETWEEN 30 AND 365),
    -- Bumped on every rules change, so clients can be told the rules changed.
    rules_updated_at       TIMESTAMPTZ   NOT NULL DEFAULT now(),
    created_at             TIMESTAMPTZ   NOT NULL DEFAULT now(),
    updated_at             TIMESTAMPTZ   NOT NULL DEFAULT now()
);

-- A client's balance at one venue. Bonuses never move between venues.
CREATE TABLE loyalty_accounts (
    id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    client_id        UUID          NOT NULL REFERENCES clients(id) ON DELETE CASCADE,
    restaurant_id    UUID          NOT NULL REFERENCES restaurants(id) ON DELETE CASCADE,
    balance          NUMERIC(12, 2) NOT NULL DEFAULT 0 CHECK (balance >= 0),
    lifetime_earned  NUMERIC(12, 2) NOT NULL DEFAULT 0,
    last_activity_at TIMESTAMPTZ   NOT NULL DEFAULT now(),
    created_at       TIMESTAMPTZ   NOT NULL DEFAULT now(),
    updated_at       TIMESTAMPTZ   NOT NULL DEFAULT now(),
    UNIQUE (client_id, restaurant_id)
);

CREATE INDEX idx_loyalty_accounts_client ON loyalty_accounts(client_id);

-- Append-only ledger: balance = sum(amount) for the account. Positive = credit, negative = debit.
CREATE TABLE loyalty_transactions (
    id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    account_id UUID          NOT NULL REFERENCES loyalty_accounts(id) ON DELETE CASCADE,
    order_id   UUID REFERENCES orders(id) ON DELETE SET NULL,
    type       VARCHAR(24)   NOT NULL CHECK (type IN (
                   'accrual',           -- earned for a delivered order
                   'accrual_reversal',  -- delivered order cancelled afterwards
                   'redemption',        -- spent on an order
                   'redemption_refund', -- that order was cancelled or its payment failed
                   'expiry',            -- burned after inactivity
                   'adjustment'         -- manual correction by support
               )),
    amount     NUMERIC(12, 2) NOT NULL,
    created_at TIMESTAMPTZ   NOT NULL DEFAULT now()
);

CREATE INDEX idx_loyalty_transactions_account ON loyalty_transactions(account_id, created_at DESC);
-- Each order-driven movement happens at most once per order (idempotent status changes / webhooks).
CREATE UNIQUE INDEX uq_loyalty_transactions_order_type
    ON loyalty_transactions(order_id, type) WHERE order_id IS NOT NULL;

ALTER TABLE orders ADD COLUMN bonus_spent NUMERIC(12, 2) NOT NULL DEFAULT 0;
ALTER TABLE orders ADD COLUMN bonus_earned NUMERIC(12, 2) NOT NULL DEFAULT 0;
-- Accrual rate fixed when the order is placed, so a rules change mid-delivery does not alter it.
-- NULL = the venue had no active program at that moment, nothing will be accrued.
ALTER TABLE orders ADD COLUMN bonus_accrual_percent NUMERIC(5, 2);
