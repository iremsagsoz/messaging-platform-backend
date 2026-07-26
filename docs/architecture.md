# Architecture

This project is a backend for a real-time messaging and centralized digital wallet learning application.

It currently follows a modular monolith approach and uses package-by-feature organization to keep responsibilities aligned with top-level domains.

Top-level feature responsibilities:
- auth: registration, login, logout, Spring Security, and server-side session authentication
- user: user accounts, profile information, and user search
- conversation: direct conversations and conversation participants
- message: messages and per-recipient message receipts
- wallet: wallet accounts, wallet transactions, and append-only ledger entries
- realtime: raw WebSocket connection handling, connection registry, JSON message protocol, and real-time events
- common: shared configuration, global exception handling, and common API response types

Technologies deliberately postponed for now include frontend code, Redis, Couchbase, RabbitMQ, Kafka, JWT, STOMP, Docker, and any implementation-specific business logic.

The architecture will evolve only when a concrete need appears.
