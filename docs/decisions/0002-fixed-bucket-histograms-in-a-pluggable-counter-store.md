# Fixed-bucket histograms in a pluggable counter store

Status: accepted (generated, pending human review)

## Context

Per class job statistics must be cheap, bounded and free of job arguments, and work with memory or Redis.

## Decision

Store only integer counters per class and hour in hashes (count, failed, retried_ok, sums and fixed histogram buckets) through a minimal incr/fetch/keys store interface; percentiles are bucket upper limits. Store errors are logged and swallowed.

## Consequences

Memory is bounded, arguments never persist, percentiles are approximate to bucket resolution, and RedisStore keys expire after 7 days.
