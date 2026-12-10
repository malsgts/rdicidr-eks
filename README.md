# rdicidr on EKS

The cluster runs the CIDR calculator in private subnets. Its API is private by default. Operators and the release runner need network access to the API and an authorized IAM role. The public application endpoint terminates HTTPS at an AWS Classic Load Balancer using an issued ACM certificate. Nginx serves the static app over HTTP behind it.

## Infrastructure and existing clusters

Use the existing Terraform state and AWS account for this cluster. Copy `infra/terraform/terraform.tfvars.example` to `terraform.tfvars` in the same directory, supply the human administrator role, and set the private source networks for the runner and administrators. If using a runner with fixed public egress, supply its trusted CIDR in `public_api_cidrs`. Confirm routing, DNS, and the administrator's ability to assume the specified role before restricting the endpoint.

The AWS account needs an IAM OIDC provider for `https://token.actions.githubusercontent.com` with the audience `sts.amazonaws.com`. Terraform looks up that shared provider and creates separate roles for publishing images and deploying the app.

```sh
terraform -chdir=infra/terraform init -lockfile=readonly
terraform -chdir=infra/terraform plan
```

For an existing installation, inspect the plan for the node rollout, removal of the old CI IAM user and key, replacement of its access entry, and changes to administrator access. The explicit admin role can be the role already associated with the cluster creator entry. If migrating to another administrator, establish and test that role's access before retiring the previous administrator. If VPC CNI is already a managed add-on, import it at the module's `aws_eks_addon.before_compute["vpc-cni"]` address before applying. Preserve any existing custom CNI settings when adopting the add-on. Protect state backups because older versions can contain the former CI secret key. Remove obsolete GitHub AWS key secrets after cutover.

## Bootstrap and delivery

1. Before applying the AWS roles, run `scripts/configure-github-security.sh` as a repository administrator. It enables private reporting, secret and dependency protections, and outside-contributor workflow approval. It configures the GitHub environments `rdicidr-build` and `rdicidr-deploy` to allow deployments **only from branch main**. The AWS role trusts the exact environment subject in this repository, so the branch restriction is part of the trust boundary. Restrict deployment runner access to trusted release workflows. Use a dedicated ephemeral Linux runner with AWS CLI, private API connectivity, and the label `rdicidr-eks-deploy`, or set the repository variable `EKS_RUNNER_LABEL` to an equivalent runner.
2. After applying the reviewed plan, set environment variable `AWS_BUILD_ROLE_ARN` in `rdicidr-build` and `AWS_DEPLOY_ROLE_ARN` in `rdicidr-deploy` from `terraform -chdir=infra/terraform output github_role_arns`. Set repository variables `AWS_REGION`, `EKS_CLUSTER`, and `ECR_REPOSITORY` (repository name) if overriding the example defaults.
3. As the cluster administrator, export `ACM_CERTIFICATE_ARN` for the app hostname and run `scripts/bootstrap-namespace.sh` from a host with API access. It installs the restricted namespace, network policies, named Deployment, release RBAC, and HTTPS Service. Repeating the bootstrap preserves the running replica count and image. This configuration uses the legacy AWS Service controller for Classic ELB, as on the source deployment. Clusters with a different LoadBalancer controller need matching annotations.
4. Once the workflow is on `main`, set the repository variable `AWS_DEPLOYMENT_ENABLED=true` and run **CD Deploy to EKS**. It tests the app, scans the AMD64 release image, pushes it to immutable ECR storage, attests the SBOM and provenance, and rolls out that digest. The deploy role can patch only the named Deployment. An app pod receives no service account token and the static site needs no outbound pod connections.
5. Verify `kubectl -n rdicidr rollout status deployment/rdicidr`, inspect `kubectl -n rdicidr get svc rdicidr-service`, and test HTTPS with the hostname on the ACM certificate. When migrating from the original `default` namespace, switch DNS after testing the new load balancer. Retire the old Service and Deployment after traffic has drained.

Pull requests run lint, app tests, CodeQL, dependency and workflow review, Terraform validation, Kubernetes schema validation, Checkov, and an image scan that blocks high and critical findings. The passive HTTP baseline runs against the built container on an isolated CI network. Reports include the image inventory and vulnerability matches. The app builds with Vite and runs its existing tests with Vitest. CI audits the complete npm lockfile and blocks high and critical advisories.

GitHub-hosted controls such as secret scanning, push protection, Dependabot security updates, private vulnerability reporting, and required checks are repository settings. The workflow and Dependabot files take effect according to GitHub's branch and event rules. For existing shared ECR registries, preserve account-wide Inspector scanning rules when adding this repository to continuous scanning.

After the security workflows have run on the target branch, configure its GitHub ruleset to require pull requests, resolved review threads, and successful checks for `test`, `infrastructure`, `Workflow security`, `Dependency review`, `image`, and both CodeQL analyses. Block force pushes and branch deletion. Enable private reporting before directing reporters to the private form, and require approval for workflow runs from outside contributors.

The submission ZIP scripts export the committed revision. Commit intended changes before packaging. This keeps local Terraform state and old CI credentials out of the archive.
