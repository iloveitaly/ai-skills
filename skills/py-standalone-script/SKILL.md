---
name: py-standalone-script
description: "Write a standalone Python script that runs with `uv run --script` and a PEP 723 header (requires Python >=3.13, dependencies declared in the script, no pip install). Use when creating a one-file script or a small Click CLI that is not part of an installable package. Log operational detail with structlog_config and print colored user-facing status, warnings, and errors."
---

# Standalone Python scripts

Start every standalone script with this header:

```python
#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.13"
# dependencies = []
# ///
```

## Dependencies

- Specify dependencies via the `dependencies` variable in the script metadata comment above. The import name and the package name can differ: import `structlog_config`, and depend on `structlog-config`.
- Do not install packages with pip or any other package manager. Assume packages will be installed when needed using `uv run --script`.

A script that uses Click and structlog-config fills the metadata like this:

```python
#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.13"
# dependencies = [
#   "click",
#   "structlog-config",
# ]
# ///
```

## CLI

Use `click` for CLI interfaces.

## Constants

When listing constants at the top of the file, include a newline between entries and, for non-obvious constants, document each constant with a comment:

```python
# matches full lowercase git shas (short or full)
SHA_REGEX = re.compile(r"^[0-9a-f]{7,40}$")

# matches any char not allowed in dns labels
SAFE_CHARS_REGEX = re.compile(r"[^a-z0-9-]")

DEFAULT_ENVIRONMENT_NAME = "production"
DEFAULT_SERVICE_NAME = "Postgres"
```

## CLI output and logging

- Use `structlog_config` for logging. Read the usage guide: <https://github.com/iloveitaly/structlog-config/>
- Use logging for operational and debugging info that goes to structured logs.
- Use CLI output for user-facing messages the user needs to see during normal execution (status updates, warnings, errors). Color these messages.

Configure logging with `structlog_config`. The guide's entry point:

```python
from structlog_config import configure_logger

log = configure_logger()

log.info("the log", key="value")
```

Read the guide for JSON logging, per-logger levels, and exception rendering before expanding beyond that.

Color user-facing Click output with `click.secho` or `click.style`. Send operational and debugging detail through the structlog logger.
