#!/usr/bin/env bash
# Export the committed project. Local state, provider caches and credentials
# can sit alongside Terraform sources and must stay out of the submission.
set -euo pipefail
cd "$(dirname "$0")"
archive="$(basename "$PWD").zip"
git archive --format=zip --output="$archive" HEAD
echo "Exported committed files to $archive"
