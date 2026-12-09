output "region" {
  value = var.region
}

output "ecr_repository_url" {
  description = "Push images here; also the value for the CD ECR_REPOSITORY/registry."
  value       = aws_ecr_repository.app.repository_url
}

output "cluster_name" {
  value = module.eks.cluster_name
}

output "update_kubeconfig_command" {
  description = "Run this to point kubectl at the cluster."
  value       = "aws eks update-kubeconfig --name ${module.eks.cluster_name} --region ${var.region}"
}

output "github_role_arns" {
  value = { for name, role in aws_iam_role.github : name => role.arn }
}

output "vpc_cidr" {
  value = module.vpc.vpc_cidr_block
}
