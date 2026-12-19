# Backlog

Known bugs and ideas that no pull request has taken up yet.

- **`stop-dev-server` needs `lsof`.** It refuses every port where `lsof` isn't installed, as on Linux machines without it, including the development VM and both apps' dev shells. The README also presents its Claude Code settings entry as a required step, though it does nothing where sessions run in bypass mode.
