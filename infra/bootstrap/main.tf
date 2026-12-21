# Run ONCE from your computer (local state). It creates:
#  1. The S3 bucket that stores the Terraform state of the main project.
#  2. An IAM role that GitHub Actions can assume with OIDC (no access keys stored in GitHub).
terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "github_repo" {
  description = "owner/name of your GitHub repo, e.g. NePA13/mibici-realtime-pipeline"
  type        = string
}

variable "github_owner_id" {
  description = "Numeric id of the repo owner (https://api.github.com/users/<owner> -> id)"
  type        = string
}

variable "github_repo_id" {
  description = "Numeric id of the repo (https://api.github.com/repos/<owner>/<repo> -> id)"
  type        = string
}

variable "create_oidc_provider" {
  description = "An AWS account can only have ONE GitHub OIDC provider. false = reuse the existing one"
  type        = bool
  default     = false
}

provider "aws" {
  region = var.aws_region
}

data "aws_caller_identity" "current" {}

locals {
  owner = split("/", var.github_repo)[0]
  repo  = split("/", var.github_repo)[1]

  # GitHub uses the classic "owner/repo" subject for old repos and the immutable
  # "owner@id/repo@id" subject for repos created after July 15, 2026. Accept both.
  subjects = [
    "repo:${var.github_repo}:ref:refs/heads/main",
    "repo:${var.github_repo}:pull_request",
    "repo:${local.owner}@${var.github_owner_id}/${local.repo}@${var.github_repo_id}:ref:refs/heads/main",
    "repo:${local.owner}@${var.github_owner_id}/${local.repo}@${var.github_repo_id}:pull_request",
  ]

  oidc_provider_arn = var.create_oidc_provider ? aws_iam_openid_connect_provider.github[0].arn : data.aws_iam_openid_connect_provider.github[0].arn
}

resource "aws_s3_bucket" "tf_state" {
  bucket = "mibici-pipeline-tfstate-${data.aws_caller_identity.current.account_id}"
}

resource "aws_s3_bucket_versioning" "tf_state" {
  bucket = aws_s3_bucket.tf_state.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "tf_state" {
  bucket                  = aws_s3_bucket.tf_state.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_iam_openid_connect_provider" "github" {
  count          = var.create_oidc_provider ? 1 : 0
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

data "aws_iam_openid_connect_provider" "github" {
  count = var.create_oidc_provider ? 0 : 1
  url   = "https://token.actions.githubusercontent.com"
}

data "aws_iam_policy_document" "github_trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [local.oidc_provider_arn]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }
    # Only the main branch and pull requests of YOUR repo can use this role
    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values   = local.subjects
    }
  }
}

resource "aws_iam_role" "github_actions" {
  name                 = "mibici-pipeline-github-actions"
  assume_role_policy   = data.aws_iam_policy_document.github_trust.json
  max_session_duration = 3600
}

# Terraform has to create IAM roles, Lambdas, CloudFront, etc., so it needs broad
# permissions. The trust policy above is what keeps it safe: only your repo can use it.
resource "aws_iam_role_policy_attachment" "github_actions_admin" {
  role       = aws_iam_role.github_actions.name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}

output "state_bucket" {
  value = aws_s3_bucket.tf_state.bucket
}

output "github_role_arn" {
  value = aws_iam_role.github_actions.arn
}
