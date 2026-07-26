-- =========================================================
-- V1 - Initial Database Schema
-- PostgreSQL
-- =========================================================


-- =========================================================
-- ENUM TYPES
-- =========================================================

CREATE TYPE conversation_type AS ENUM (
    'DIRECT',
    'GROUP'
);

CREATE TYPE message_type AS ENUM (
    'TEXT',
    'WALLET_TRANSFER',
    'SYSTEM'
);

CREATE TYPE receipt_status AS ENUM (
    'PENDING',
    'DELIVERED',
    'READ'
);

CREATE TYPE wallet_type AS ENUM (
    'USER',
    'TREASURY'
);

CREATE TYPE wallet_status AS ENUM (
    'ACTIVE',
    'FROZEN',
    'CLOSED'
);

CREATE TYPE wallet_transaction_type AS ENUM (
    'TRANSFER',
    'INITIAL_CREDIT'
);

CREATE TYPE wallet_transaction_status AS ENUM (
    'PENDING',
    'COMPLETED',
    'FAILED'
);

CREATE TYPE ledger_entry_type AS ENUM (
    'DEBIT',
    'CREDIT'
);


-- =========================================================
-- USERS
-- =========================================================

CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    username VARCHAR(50) NOT NULL,
    email VARCHAR(255) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    display_name VARCHAR(100) NOT NULL,

    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    last_seen_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT uk_users_username
        UNIQUE (username),

    CONSTRAINT uk_users_email
        UNIQUE (email),

    CONSTRAINT ck_users_username_not_blank
        CHECK (length(trim(username)) > 0),

    CONSTRAINT ck_users_email_not_blank
        CHECK (length(trim(email)) > 0),

    CONSTRAINT ck_users_password_hash_not_blank
        CHECK (length(trim(password_hash)) > 0),

    CONSTRAINT ck_users_display_name_not_blank
        CHECK (length(trim(display_name)) > 0),

    CONSTRAINT ck_users_updated_at
        CHECK (updated_at >= created_at)
);


-- =========================================================
-- CONVERSATIONS
-- =========================================================

CREATE TABLE conversations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    type conversation_type NOT NULL,
    direct_key VARCHAR(100),

    created_by_user_id UUID NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT uk_conversations_direct_key
        UNIQUE (direct_key),

    CONSTRAINT fk_conversations_created_by
        FOREIGN KEY (created_by_user_id)
        REFERENCES users(id)
        ON DELETE RESTRICT,

    CONSTRAINT ck_conversations_direct_key
        CHECK (
            (
                type = 'DIRECT'
                AND direct_key IS NOT NULL
                AND length(trim(direct_key)) > 0
            )
            OR
            (
                type = 'GROUP'
                AND direct_key IS NULL
            )
        ),

    CONSTRAINT ck_conversations_updated_at
        CHECK (updated_at >= created_at)
);


-- =========================================================
-- CONVERSATION PARTICIPANTS
-- =========================================================

CREATE TABLE conversation_participants (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    conversation_id UUID NOT NULL,
    user_id UUID NOT NULL,

    joined_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    left_at TIMESTAMPTZ,

    CONSTRAINT fk_conversation_participants_conversation
        FOREIGN KEY (conversation_id)
        REFERENCES conversations(id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_conversation_participants_user
        FOREIGN KEY (user_id)
        REFERENCES users(id)
        ON DELETE RESTRICT,

    CONSTRAINT uk_conversation_participant
        UNIQUE (conversation_id, user_id),

    CONSTRAINT ck_conversation_participant_left_at
        CHECK (left_at IS NULL OR left_at >= joined_at)
);

CREATE INDEX idx_conversation_participant_user
    ON conversation_participants(user_id);


-- =========================================================
-- MESSAGES
-- =========================================================

CREATE TABLE messages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    client_message_id UUID NOT NULL,

    conversation_id UUID NOT NULL,
    sender_id UUID NOT NULL,

    message_type message_type NOT NULL,
    content TEXT,

    related_transaction_id UUID,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_messages_conversation
        FOREIGN KEY (conversation_id)
        REFERENCES conversations(id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_messages_sender
        FOREIGN KEY (sender_id)
        REFERENCES users(id)
        ON DELETE RESTRICT,

    CONSTRAINT uk_message_sender_client_id
        UNIQUE (sender_id, client_message_id),

    CONSTRAINT uk_messages_related_transaction
        UNIQUE (related_transaction_id),

    CONSTRAINT ck_messages_content_by_type
        CHECK (
            (
                message_type = 'TEXT'
                AND content IS NOT NULL
                AND length(trim(content)) > 0
                AND related_transaction_id IS NULL
            )
            OR
            (
                message_type = 'WALLET_TRANSFER'
                AND related_transaction_id IS NOT NULL
            )
            OR
            (
                message_type = 'SYSTEM'
                AND related_transaction_id IS NULL
            )
        )
);

CREATE INDEX idx_message_conversation_created
    ON messages(conversation_id, created_at DESC);

CREATE INDEX idx_message_sender
    ON messages(sender_id);


-- =========================================================
-- MESSAGE RECEIPTS
-- =========================================================

CREATE TABLE message_receipts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    message_id UUID NOT NULL,
    recipient_id UUID NOT NULL,

    status receipt_status NOT NULL DEFAULT 'PENDING',

    delivered_at TIMESTAMPTZ,
    read_at TIMESTAMPTZ,

    CONSTRAINT fk_message_receipts_message
        FOREIGN KEY (message_id)
        REFERENCES messages(id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_message_receipts_recipient
        FOREIGN KEY (recipient_id)
        REFERENCES users(id)
        ON DELETE RESTRICT,

    CONSTRAINT uk_message_receipt_recipient
        UNIQUE (message_id, recipient_id),

    CONSTRAINT ck_message_receipt_status_timestamps
        CHECK (
            (
                status = 'PENDING'
                AND delivered_at IS NULL
                AND read_at IS NULL
            )
            OR
            (
                status = 'DELIVERED'
                AND delivered_at IS NOT NULL
                AND read_at IS NULL
            )
            OR
            (
                status = 'READ'
                AND delivered_at IS NOT NULL
                AND read_at IS NOT NULL
            )
        ),

    CONSTRAINT ck_message_receipt_timestamp_order
        CHECK (
            read_at IS NULL
            OR read_at >= delivered_at
        )
);

CREATE INDEX idx_message_receipt_recipient_status
    ON message_receipts(recipient_id, status);


-- =========================================================
-- WALLETS
-- =========================================================

CREATE TABLE wallets (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    user_id UUID,

    wallet_type wallet_type NOT NULL,
    currency_code VARCHAR(10) NOT NULL DEFAULT 'DEMO',
    status wallet_status NOT NULL DEFAULT 'ACTIVE',

    current_balance DECIMAL(19,8) NOT NULL DEFAULT 0,
    version BIGINT NOT NULL DEFAULT 0,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_wallets_user
        FOREIGN KEY (user_id)
        REFERENCES users(id)
        ON DELETE RESTRICT,

    CONSTRAINT uk_user_wallet_currency
        UNIQUE (user_id, currency_code),

    CONSTRAINT ck_wallet_balance_non_negative
        CHECK (
            wallet_type = 'TREASURY'
            OR current_balance >= 0
        ),

    CONSTRAINT ck_wallet_user_type
        CHECK (
            (wallet_type = 'USER' AND user_id IS NOT NULL)
            OR
            (wallet_type = 'TREASURY' AND user_id IS NULL)
        ),

    CONSTRAINT ck_wallet_currency_not_blank
        CHECK (length(trim(currency_code)) > 0),

    CONSTRAINT ck_wallet_version_non_negative
        CHECK (version >= 0),

    CONSTRAINT ck_wallets_updated_at
        CHECK (updated_at >= created_at)
);

CREATE UNIQUE INDEX uk_treasury_wallet_currency
    ON wallets(currency_code)
    WHERE wallet_type = 'TREASURY';


-- =========================================================
-- WALLET TRANSACTIONS
-- =========================================================

CREATE TABLE wallet_transactions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    idempotency_key UUID NOT NULL,
    initiated_by_user_id UUID,

    transaction_type wallet_transaction_type NOT NULL,
    status wallet_transaction_status NOT NULL DEFAULT 'PENDING',

    sender_wallet_id UUID NOT NULL,
    receiver_wallet_id UUID NOT NULL,

    amount DECIMAL(19,8) NOT NULL,
    currency_code VARCHAR(10) NOT NULL DEFAULT 'DEMO',

    conversation_id UUID,

    description VARCHAR(255),
    failure_reason VARCHAR(500),

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    completed_at TIMESTAMPTZ,
    failed_at TIMESTAMPTZ,

    CONSTRAINT uk_wallet_transaction_idempotency
        UNIQUE (idempotency_key),

    CONSTRAINT fk_wallet_transaction_initiator
        FOREIGN KEY (initiated_by_user_id)
        REFERENCES users(id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_wallet_transaction_sender
        FOREIGN KEY (sender_wallet_id)
        REFERENCES wallets(id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_wallet_transaction_receiver
        FOREIGN KEY (receiver_wallet_id)
        REFERENCES wallets(id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_wallet_transaction_conversation
        FOREIGN KEY (conversation_id)
        REFERENCES conversations(id)
        ON DELETE RESTRICT,

    CONSTRAINT ck_wallet_transaction_amount
        CHECK (amount > 0),

    CONSTRAINT ck_wallet_transaction_wallets
        CHECK (sender_wallet_id <> receiver_wallet_id),

    CONSTRAINT ck_wallet_transaction_currency_not_blank
        CHECK (length(trim(currency_code)) > 0),

    CONSTRAINT ck_wallet_transaction_status_timestamps
        CHECK (
            (
                status = 'PENDING'
                AND completed_at IS NULL
                AND failed_at IS NULL
            )
            OR
            (
                status = 'COMPLETED'
                AND completed_at IS NOT NULL
                AND completed_at >= created_at
                AND failed_at IS NULL
            )
            OR
            (
                status = 'FAILED'
                AND completed_at IS NULL
                AND failed_at IS NOT NULL
                AND failed_at >= created_at
            )
        ),

    CONSTRAINT ck_wallet_transaction_failure_reason
        CHECK (
            (
                status = 'FAILED'
                AND failure_reason IS NOT NULL
                AND length(trim(failure_reason)) > 0
            )
            OR
            (
                status IN ('PENDING', 'COMPLETED')
                AND failure_reason IS NULL
            )
        )
);

CREATE INDEX idx_wallet_transaction_sender_created
    ON wallet_transactions(sender_wallet_id, created_at DESC);

CREATE INDEX idx_wallet_transaction_receiver_created
    ON wallet_transactions(receiver_wallet_id, created_at DESC);

CREATE INDEX idx_wallet_transaction_conversation_created
    ON wallet_transactions(conversation_id, created_at DESC);

CREATE INDEX idx_wallet_transaction_status_created
    ON wallet_transactions(status, created_at DESC);


-- messages.related_transaction_id references wallet_transactions,
-- so this foreign key is added after wallet_transactions is created.

ALTER TABLE messages
    ADD CONSTRAINT fk_messages_related_transaction
    FOREIGN KEY (related_transaction_id)
    REFERENCES wallet_transactions(id)
    ON DELETE RESTRICT;


-- =========================================================
-- LEDGER ENTRIES
-- =========================================================

CREATE TABLE ledger_entries (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    transaction_id UUID NOT NULL,
    wallet_id UUID NOT NULL,

    entry_type ledger_entry_type NOT NULL,

    amount DECIMAL(19,8) NOT NULL,
    balance_after DECIMAL(19,8) NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_ledger_entries_transaction
        FOREIGN KEY (transaction_id)
        REFERENCES wallet_transactions(id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_ledger_entries_wallet
        FOREIGN KEY (wallet_id)
        REFERENCES wallets(id)
        ON DELETE RESTRICT,

    CONSTRAINT uk_ledger_transaction_wallet
        UNIQUE (transaction_id, wallet_id),

    CONSTRAINT ck_ledger_entry_amount
        CHECK (amount > 0)
);

CREATE INDEX idx_ledger_wallet_created
    ON ledger_entries(wallet_id, created_at DESC);
