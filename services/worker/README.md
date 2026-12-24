# Production worker (planned)
The asynchronous worker is not enabled yet. The production implementation must use a durable queue and include:
- idempotency keys for every stage
- persisted checkpoints and resumable jobs
- bounded retries with exponential backoff
- per-project budget checks before paid provider calls
- graceful shutdown and job status reporting

Do not connect paid media providers until cost estimates and explicit user approval are implemented.
