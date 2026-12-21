#!/usr/bin/env bash
# Writes this case's fixture repo into the run's workspace (needs --scaffold).
set -euo pipefail
printf '# Plants\n' > README.md
mkdir -p docs/specs
printf '# Specs\n\nSpec documents for this project.\n' > docs/specs/README.md
git init -q -b main
git add -A
git -c user.name=fixture -c user.email=fixture@example.test commit -qm "empty project"
