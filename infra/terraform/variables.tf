variable "region" {
  description = "AWS region for all resources."
  type        = string
  default     = "us-east-1"
}

variable "project" {
  description = "Name prefix applied to all resources."
  type        = string
  default     = "rdicidr"
}

variable "cluster_name" {
  description = "EKS cluster name."
  type        = string
  default     = "rdicidr-eks"
}

variable "kubernetes_version" {
  description = "EKS control-plane version. Pick one currently on EKS standard support."
  type        = string
  default     = "1.34"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "node_instance_types" {
  description = "Instance types for the managed node group."
  type        = list(string)
  default     = ["t3.medium"]
}

variable "node_desired_size" {
  description = "Desired number of worker nodes."
  type        = number
  default     = 2
}

variable "node_min_size" {
  description = "Minimum number of worker nodes."
  type        = number
  default     = 2
}

variable "node_max_size" {
  description = "Maximum number of worker nodes."
  type        = number
  default     = 3
}

variable "admin_role_arn" {
  description = "Existing IAM role for human cluster administration."
  type        = string
  validation {
    condition     = can(regex("^arn:aws:iam::[0-9]{12}:role/.+$", var.admin_role_arn))
    error_message = "Provide an IAM role ARN, including its path if applicable."
  }
}

variable "public_api_cidrs" {
  description = "Optional fixed public egress ranges for trusted API clients. Empty disables the public endpoint."
  type        = list(string)
  default     = []
  validation {
    condition     = alltrue([for cidr in var.public_api_cidrs : can(cidrnetmask(cidr)) && try(tonumber(split("/", cidr)[1]) >= 16, false)])
    error_message = "Use trusted IPv4 client networks of /16 or narrower."
  }
}

variable "private_api_cidrs" {
  description = "Private source networks for runners and administrators with VPC connectivity."
  type        = list(string)
  default     = []
  validation {
    condition     = alltrue([for cidr in var.private_api_cidrs : can(cidrnetmask(cidr)) && try(tonumber(split("/", cidr)[1]) >= 16, false)])
    error_message = "Use trusted IPv4 client networks of /16 or narrower."
  }
}

variable "tags" {
  description = "Tags applied to all resources."
  type        = map(string)
  default = {
    Project   = "rdicidr"
    ManagedBy = "terraform"
  }
}
