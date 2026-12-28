# Security notes

## Threat model

The gem `u539-sidekiq-job-insights` runs inside the Sidekiq server. Its only I/O is the client passed
to `RedisStore` and the warnings it writes to the logger.

Defended:

- **Job arguments**: never read or stored, so secrets passed as job arguments do not reach the store.
- **Store failures**: an exception from the store does not fail the job; it is logged as the warning
  `insights store failed`.
- **Memory growth**: `MemoryStore` holds at most 10,000 class and hour pairs and drops the oldest.
- **Deserialization**: the gem does not use `Marshal` or YAML on input.
- **Supply chain**: `sidekiq` is the only runtime dependency; dependencies are pinned by the committed
  `Gemfile.lock`; bundler-audit and OSV-Scanner check the lock file; actions are pinned by commit SHA.
- **Secrets in the repository**: gitleaks runs in the local gates and in CI.
- **Insecure code**: RuboCop Security cops and Semgrep rules run in the gates.

Not defended:

- **Redis access control**: `RedisStore` uses the client it is given; authentication, TLS and network
  isolation of that client are the host application's responsibility.
- **Tampering with the store**: anyone who can write to the Redis keys or to the process memory can
  change the counters; the gem does not sign or verify them.
- **Timing data as information**: durations, waits and class names are stored as plain counters and
  can reveal workload patterns to anyone who can read the store.
- **Redis load**: `report` walks the whole database with `SCAN`; it does not block the server, but takes longer on a large one.
- **Untested Redis behaviour**: `RedisStore` was tested only with a double, never against a Redis server.

## Publishing

Releases are git tags. Publishing on RubyGems requires an account with MFA (`rubygems_mfa_required`);
those credentials are never stored in the repository.

To report a vulnerability, see [SECURITY.md](../SECURITY.md).
