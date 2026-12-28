# Stack

## Used

| Tool | Why |
|---|---|
| Ruby 4.0 | The current stable branch; frozen string literals in every file. |
| Bundler | The standard dependency manager; `Gemfile.lock` committed, frozen installs, gem built from `library.gemspec`. |
| Sidekiq 8 | The only runtime dependency (`>= 8, < 9`), used for the server middleware. |
| RuboCop + rubocop-rspec | Layout (format gate) and lint, including Security and RSpec cops. |
| RSpec + SimpleCov | Specs, seeded property specs and line coverage of `lib/`, which the gate reads. |
| YARD | The docs gate: public modules, classes, constants and methods are documented. |
| Semgrep CE + OSV-Scanner | Static rules; OSV advisories over `Gemfile.lock`. |
| bundler-audit | The Ruby Advisory Database for every locked gem. |
| gitleaks | Secret scanning locally and in CI. |
| GitHub Actions + Dependabot | CI wrapper over the local gates; weekly dependency updates. |

## Discarded

| Tool | Why not |
|---|---|
| Standard | RuboCop with an explicit configuration covers the same ground and keeps every cop visible. |
| Steep/RBS, Sorbet | A second source of truth for a small library; RuboCop and the specs cover it. |
| Minitest | RSpec is the template's test framework; one framework is enough. |
| rantly, prop_check | A seeded `Random` gives reproducible property specs without another gem. |
| Rake | The gates are one script, `scripts/check.rb`, run the same way by CI and contributors. |
| Shell scripts for gates | Not portable to Windows; the gates are a Ruby script. |
