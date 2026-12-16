#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
bash Tests/cleanup.sh
bash Tests/app.sh
