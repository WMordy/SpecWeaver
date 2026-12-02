# GitHub Actions example

Run SpecWeaver from a GitHub workflow without cloning or building it: the
[composite action](../../action.yml) installs the release tarball, installs k6,
runs the load test, and exposes the results path. It is the same action that
[`.github/workflows/smoke.yml`](../../.github/workflows/smoke.yml) exercises on
every push and pull request.

## Prerequisites

- A GitHub repository (Actions enabled).
- A committed SpecWeaver config plus the OpenAPI document it references.
- An API the runner can reach. The checked-in workflow targets the bundled POC
  API, so it runs unchanged inside SpecWeaver; in your own repository, replace
  that step with your service and point `config` at your file.
- Nothing to install on the runner: the action installs Node.js and k6 unless
  `install-k6: "false"` reuses an existing k6.

## Index

| Example | Workflow | Teaches |
|---|---|---|
| [Load test on pull requests and a schedule](#load-test-on-pull-requests-and-a-schedule) | [`load-test.yml`](load-test.yml) | `uses:` the action, inputs, artifacts, `fail-on-check-failure` |

## Load test on pull requests and a schedule

- **Path:** [`load-test.yml`](load-test.yml) with
  [`../poc-api/specweaver.config.yaml`](../poc-api/specweaver.config.yaml).
- **Teaches:** installing the action, passing `config`/`vus`/`duration`/`out`,
  uploading the results JSON, and gating the job with
  `fail-on-check-failure: "true"`.
- **Prerequisites:** a GitHub repository; for the unchanged file, run it from
  SpecWeaver. In another repository, swap `uses: ./` for
  `uses: WMordy/SpecWeaver@v1.0.2` and replace the POC step with your API.
- **Expected stdout (typical):** the action logs the normal SpecWeaver summary
  followed by `Results file: .../specweaver-results.json`; the artifact contains
  that file with `outcome: success` and six per-operation entries under
  `checks`.
- **Expected exit code:** `0` on a healthy run; `1` when any check fails and
  `fail-on-check-failure` is `"true"`. The upload step uses `if: always()`, so
  results are kept even when the run fails.
- **Cleanup:** none; the runner is discarded. Download the artifact from the
  workflow run page.

## Notes

- `actions/checkout` must run before the action: `config` and the spec paths
  inside it resolve from the workspace.
- Relative `config`, spec, and `out` paths resolve from `working-directory`
  (default: the workspace root).
- `version` takes `latest` or a release tag such as `v1.0.2`; the tag must
  contain `action.yml`.
- `results-file` and `specweaver-version` outputs are only written on success,
  so read them in a later step as `${{ steps.specweaver.outputs.results-file }}`.
- To run the same action locally without GitHub, build the container instead;
  see [Docker](../../README.md#docker) in the main README.

## Deferred

- The action does not start your API, provision a database, or publish to npm
  (SPEC-53).
- Only `linux/amd64` images are published; multi-arch support is not planned.
- SpecWeaver does not integrate with k6 Cloud. See
  [ROADMAP.md](../../ROADMAP.md) for the current deferral list.
