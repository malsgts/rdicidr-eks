module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "20.37.2"

  cluster_name    = var.cluster_name
  cluster_version = var.kubernetes_version

  cluster_endpoint_private_access      = true
  cluster_endpoint_public_access       = length(var.public_api_cidrs) > 0
  cluster_endpoint_public_access_cidrs = var.public_api_cidrs
  cluster_security_group_additional_rules = length(var.private_api_cidrs) == 0 ? {} : {
    api_clients = {
      description = "HTTPS from deployment runners and administrators"
      type        = "ingress"
      protocol    = "tcp"
      from_port   = 443
      to_port     = 443
      cidr_blocks = var.private_api_cidrs
    }
  }

  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnets

  cluster_enabled_log_types                = ["api", "audit", "authenticator", "controllerManager", "scheduler"]
  cloudwatch_log_group_retention_in_days   = 30
  enable_cluster_creator_admin_permissions = false
  cluster_addons = {
    vpc-cni = {
      before_compute              = true
      configuration_values        = jsonencode({ enableNetworkPolicy = "true" })
      resolve_conflicts_on_update = "PRESERVE"
    }
  }

  eks_managed_node_groups = {
    default = {
      metadata_options = {
        http_endpoint               = "enabled"
        http_tokens                 = "required"
        http_put_response_hop_limit = 1
      }
      block_device_mappings = {
        root = {
          device_name = "/dev/xvda"
          ebs = {
            encrypted             = true
            volume_type           = "gp3"
            volume_size           = 20
            delete_on_termination = true
          }
        }
      }
      instance_types = var.node_instance_types
      desired_size   = var.node_desired_size
      min_size       = var.node_min_size
      max_size       = var.node_max_size
    }
  }

  access_entries = {
    # Keep the original state address when the explicit role is the existing admin.
    cluster_creator = {
      principal_arn = var.admin_role_arn
      policy_associations = {
        admin = {
          policy_arn   = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
          access_scope = { type = "cluster" }
        }
      }
    }
    deploy = {
      principal_arn     = aws_iam_role.github["deploy"].arn
      kubernetes_groups = ["rdicidr-deployers"]
    }
  }

  tags = var.tags
}
