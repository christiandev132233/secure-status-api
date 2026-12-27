output "app_url" {
  value = "http://${aws_instance.app.public_ip}"
}

# scripts/save-github-variables.sh copies these into GitHub
output "github_variables" {
  value = {
    AWS_REGION         = var.region
    AWS_ROLE_ARN       = aws_iam_role.github.arn
    ECR_REPOSITORY_URL = aws_ecr_repository.app.repository_url
    INSTANCE_ID        = aws_instance.app.id
    DEPLOY_DOCUMENT    = aws_ssm_document.deploy.name
  }
}
