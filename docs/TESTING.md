# Testing

## Running

```sh
bundle exec rspec        # specs, property specs included
ruby scripts/check.rb    # every gate, as CI runs it
```

## Policy

- Line coverage of `lib/` (measured by SimpleCov) must stay at or above 80 %; the gate fails below it.
- Specs exercise the public API and assert observable effects: returned values, raised errors and
  their messages.
- Property specs check invariants over inputs generated with a seeded `Random`, so every run uses the
  same cases.
- Specs cover the behaviour in the README: the histogram bucket limits, the attempt rule for
  `retry_count`, the report fields, the 7 day Redis expiry, the warning on a failing store, and that
  job arguments are never stored.
- The `RedisStore` specs use a double that records the `HINCRBY` and `EXPIRE` commands; no Redis server
  is started.
- The concurrency behaviour of `MemoryStore` is checked with several threads recording samples in parallel.
- Specs are deterministic: no network, no wall clock, no dependence on order (RSpec runs them in random order).

## Layout

Specs live in `spec/`, mirroring `lib/` (`spec/trysac/sidekiq_job_insights/`), and start with
`require "spec_helper"`. Fixtures go in `spec/fixtures/` and are read with
`File.join(__dir__, "fixtures", ...)` relative to the spec.
