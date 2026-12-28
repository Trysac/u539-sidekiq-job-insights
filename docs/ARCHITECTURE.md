# Architecture

## Purpose

The gem `u539-sidekiq-job-insights` is Sidekiq middleware that records duration, waiting time,
failures and retries per job class and answers which ones need work.

## Shape

- `ServerMiddleware` times each job and passes a sample to `Insights`.
- `Insights#record` writes counters per class and hour into a store, and `Insights#report` builds one
  Hash per class from them.
- `MemoryStore` is thread-safe and bounded to 10,000 class and hour pairs; the oldest pair is dropped.
- `RedisStore` writes with `HINCRBY` and `EXPIRE`; keys expire 7 days after the last write.
- Attempt numbers come from `retry_count`: absent is attempt 1, `0` is attempt 2, `1` is attempt 3.
- Durations go into fixed histogram limits (5 to 60000 ms); percentiles return the upper limit of the
  bucket that holds them.
- `RedisStore` lists its keys with `SCAN` and was tested only with a double, not a Redis server.
- Job arguments are never read or stored; a failing store only logs the warning `insights store failed`.
- The library core does not require Sidekiq; the middleware is registered in the Sidekiq chain by the host application.

## Quality contract

`scripts/check.rb` is the single definition of the gates. See [TESTING.md](TESTING.md).

## Decisions

The design choices are the fixed histogram limits, the bounded in-memory store, the 7 day Redis key
expiry and the rule that job arguments are never stored.
