#!/usr/bin/env bash
# Run once as a repository administrator before applying the AWS roles.
set -euo pipefail
repo=repos/malsgts/rdicidr-eks
gh api -X PUT "$repo/vulnerability-alerts"
gh api -X PUT "$repo/automated-security-fixes"
gh api -X PUT "$repo/private-vulnerability-reporting"
gh api --silent -X PATCH "$repo" --input - <<'JSON'
{"security_and_analysis":{"secret_scanning":{"status":"enabled"},"secret_scanning_push_protection":{"status":"enabled"}}}
JSON
gh api -X PUT "$repo/actions/permissions/fork-pr-contributor-approval" -f approval_policy=all_external_contributors

# Configure only the two environments named in the AWS trust policies.
# Preserve any reviewers or other protections already on an existing environment.
existing="$(gh api --paginate "$repo/environments" --jq '.environments[].name')"
for name in rdicidr-build rdicidr-deploy; do
  env_path="$repo/environments/$name"
  if ! grep -Fxq "$name" <<< "$existing"; then
    gh api --silent -X PUT "$env_path" --input - <<'JSON'
{"deployment_branch_policy":{"protected_branches":false,"custom_branch_policies":true}}
JSON
  fi
  if [[ "$(gh api "$env_path" --jq '.deployment_branch_policy.custom_branch_policies')" != true ]]; then
    echo "Configure $name to allow only the main branch before granting AWS access." >&2
    exit 1
  fi
  policies="$(gh api --paginate "$env_path/deployment-branch-policies" --jq '.branch_policies[] | [.type,.name] | @tsv')"
  if [[ -z "$policies" ]]; then
    gh api --silent -X POST "$env_path/deployment-branch-policies" -f type=branch -f name=main
  elif [[ "$policies" != $'branch\tmain' ]]; then
    echo "Review the existing policies for $name. Its AWS role requires main-only access." >&2
    exit 1
  fi
  echo "$name allows deployments from main."
done
