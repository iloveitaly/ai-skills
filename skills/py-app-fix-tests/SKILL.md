---
name: py-app-fix-tests
description: "Make unit tests, command tests, and integration tests pass in a Python app. Use when asked to fix pytest failures, get the suite green, or debug tests under tests/integration. Run unit and command tests first with `pytest --exclude tests/integration`, change test code before application code, then fix integration tests (rerun a failure once in case it is flaky, inspect Playwright screenshots, and open the dev server). Stop instead of working around tooling, browser, or service-connection failures. For recorded integration-test videos, slow-motion UX review, pull-request alignment, or missing visual snapshots, use py-app-integration-test-videos instead."
---

# Fix tests

Get the automated test suite passing: unit tests, command tests, then integration tests.

`py-app-integration-test-videos` covers recorded video, slow-motion UX review, pull-request alignment, and missing visual snapshots. Use that skill when the task is to record or watch Playwright videos. Use this skill when the task is to make tests pass.

## Unit and command tests

Focus on all unit and command tests first:

```bash
pytest --exclude tests/integration
```

Make sure they pass, and fix errors. If you run into anything very odd, stop and tell the user.

Mutate test code first. If you think application code should change, say so and wait before editing it.

## Integration tests

After unit and command tests pass, focus on integration tests in `tests/integration`.

Integration tests are not deterministic. If an integration test fails, run that test again before treating the failure as real. If the rerun passes, report it as a flake and do not change code for a failure you could not reproduce. If it fails again, fix it.

If it fails because of a visual error, check `tmp/test-results/playwright/` for a screenshot of the failing test and inspect that screenshot.

For additional debugging, view the development version of the site at `$PYTHON_TEST_SERVER_HOST` in a browser.

## Where to run

Do not attempt to perform this task in a sandbox. Service connections require access to host networking.

## When to stop

If you get stuck or seem to be in a loop, give a short summary of exactly where you are running into trouble, tell the user, and stop working.

Do not attempt to solve these issues:

- `just`, `direnv`, and `js_build` should always run or exist.
- Chromium, Chrome, or Playwright not working properly.
- Postgres, Redis, or other service connection errors.

If you run into these errors, stop immediately and tell the user with a summary of the problem. Do not keep retrying them or invent workarounds.
