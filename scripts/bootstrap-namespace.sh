#!/usr/bin/env bash
# Run with the EKS administrator role and the intended Terraform state.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${ACM_CERTIFICATE_ARN:?Set the issued ACM certificate ARN for the public hostname}"
region="$(terraform -chdir=infra/terraform output -raw region)"
vpc_cidr="$(terraform -chdir=infra/terraform output -raw vpc_cidr)"
cluster="$(terraform -chdir=infra/terraform output -raw cluster_name)"
cluster_arn="$(aws eks describe-cluster --name "$cluster" --region "$region" --query cluster.arn --output text)"
account="$(cut -d: -f5 <<< "$cluster_arn")"
[[ "$ACM_CERTIFICATE_ARN" =~ ^arn:aws:acm:[a-z0-9-]+:[0-9]{12}:certificate/[a-f0-9-]+$ &&
   "$ACM_CERTIFICATE_ARN" == "arn:aws:acm:$region:$account:certificate/"* ]] || { echo "Certificate must be in the cluster account and region." >&2; exit 1; }
[[ "$vpc_cidr" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}/[0-9]{1,2}$ ]] || exit 1
kubeconfig_dir="$(mktemp -d)"
export KUBECONFIG="$kubeconfig_dir/config"
trap 'rm -f "$KUBECONFIG"; rmdir "$kubeconfig_dir"' EXIT
aws eks update-kubeconfig --name "$cluster" --region "$region"
kubectl apply -f k8s/namespace.yaml
sed "s|VPC_CIDR|$vpc_cidr|" k8s/networkpolicy.yaml | kubectl apply -f -
kubectl apply -f k8s/deployer.yaml
# Seed the named Deployment once so CD never needs permission to create workloads.
existing="$(kubectl -n rdicidr get deployment rdicidr --ignore-not-found -o name)"
if [[ -z "$existing" ]]; then
  sed -e 's|IMAGE_PLACEHOLDER|rdicidr:bootstrap|' -e 's|replicas: 2|replicas: 0|' k8s/deployment.yaml |
    kubectl apply --server-side --field-manager=rdicidr-release -f -
fi
sed "s|ACM_CERTIFICATE_ARN|$ACM_CERTIFICATE_ARN|" k8s/service.yaml | kubectl apply -f -
