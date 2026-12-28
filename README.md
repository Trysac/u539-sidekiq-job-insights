# sidekiq-job-insights

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![CI](https://github.com/Trysac/u539-sidekiq-job-insights/actions/workflows/ci.yml/badge.svg)](https://github.com/Trysac/u539-sidekiq-job-insights/actions/workflows/ci.yml)

Sidekiq middleware that records duration, waiting time, failures and retries per job class and answers which ones need work

## Problem

The Sidekiq page shows totals. It does not show which class got slower, or which one only works on
its third try. This middleware keeps small counters per job class and hour, and reports
percentiles, the failure rate and the jobs that worked only after a retry.

## Install

```ruby
# Gemfile
gem "u539-sidekiq-job-insights", git: "https://github.com/Trysac/u539-sidekiq-job-insights", require: "trysac/sidekiq_job_insights"
```

The gem is not published on RubyGems, so it is installed from the repository. It requires Ruby 4.0 or
newer and Sidekiq 8 (`>= 8, < 9`).

## Usage

Register the middleware in the Sidekiq server, usually in `config/initializers/sidekiq.rb`:

```ruby
require "sidekiq"
require "trysac/sidekiq_job_insights"

mod = Trysac::SidekiqJobInsights
INSIGHTS = mod::Insights.new(store: mod::MemoryStore.new)

Sidekiq.configure_server do |config|
  config.server_middleware { |chain| chain.add mod::ServerMiddleware, insights: INSIGHTS }
end
```

Read the statistics in the same process:

```ruby
require "trysac/sidekiq_job_insights"

insights = Trysac::SidekiqJobInsights::Insights.new(store: Trysac::SidekiqJobInsights::MemoryStore.new)
[10, 20, 30, 40, 1000].each do |ms|
  insights.record(job_class: "MailJob", duration_ms: ms, wait_ms: 5, failed: ms == 1000)
end
stats = insights.report["MailJob"]
puts stats[:count]        # => 5
puts stats[:failure_rate] # => 0.2
puts stats[:p50_ms]       # => 50
puts stats[:p99_ms]       # => 1000
```

### Report

`Insights#report` returns one Hash per job class:

- `count` and `failed`: runs, and runs that raised. Every attempt is one run.
- `failure_rate`: `failed / count`, or `nil` without runs.
- `p50_ms`, `p95_ms`, `p99_ms`: the upper limit of the histogram bucket that holds the percentile.
  The limits are 5, 10, 50, 100, 250, 500, 1000, 5000, 10000 and 60000 ms. A longer run is counted
  in the last bucket.
- `retried_ok`: runs that worked, but not on the first attempt.

### Attempts

Sidekiq sets no `retry_count` on the first attempt, and sets it to `0` for the first retry. So a
job without `retry_count` is attempt 1, `0` is attempt 2 and `1` is attempt 3.

### Stores

- `MemoryStore` is thread-safe and belongs to one process. It keeps 10,000 class and hour pairs and
  drops the oldest one after that.
- `RedisStore.new(client)` shares the counters between processes. The client must answer
  `pipelined`, `hgetall` and `scan_each` like the `redis` gem. Keys expire 7 days after the last
  write. `report` walks the whole database with `SCAN`, so it takes longer on a large one. This
  store was tested only with a double, never against a Redis server.

Job arguments are never read or stored. If the store raises, the job still ends normally and the
logger gets the warning `insights store failed`.

## Documentation

- [Architecture](docs/ARCHITECTURE.md)
- [Testing](docs/TESTING.md) and [security](docs/SECURITY.md)
- [Project record](docs/PROJECT.md) and [stack](docs/STACK.md)

## How to verify

Run `bundle exec rspec` for the specs, and `ruby scripts/check.rb` from the repository root for every
gate (format, lint, coverage, docs, security scans). The gate must pass before a pull request.

## License

[MIT](LICENSE) (c) 2026 Miguel Gomez
