# Project record

## Objective

Sidekiq middleware that records duration, waiting time, failures and retries per job class and answers
which ones need work. The Sidekiq page shows totals; this library shows which class got slower, which
fails often, and which only works after a retry, using counters per class and hour.

## Scope

- In scope: the public API `ServerMiddleware`, `Insights`, `MemoryStore` and `RedisStore`, documented in
  [README.md](../README.md) and covered by specs.
- Out of scope: a web page, alerts, and changes to Sidekiq retry rules. Anything that needs new
  dependencies or I/O without an accepted ADR.

## Timeline

| Date | Event                                                 |
| ---- | ----------------------------------------------------- |
| 2026 | Repository created from the factory utility template. |

## Effort metrics

The factory fills these values after measuring them. Until then each value reads pending measurement.

| Metric                  | Value               |
| ----------------------- | ------------------- |
| Tokens (input / output) | 157312 / 22101      |
| Hours (human)           | pending measurement |
| Cost (USD)              | 0.1860              |
