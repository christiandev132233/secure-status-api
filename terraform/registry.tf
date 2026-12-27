# Private store for the Docker images
resource "aws_ecr_repository" "app" {
  #checkov:skip=CKV_AWS_136:Default AES-256 encryption is enough here; a KMS key costs extra
  name                 = var.project
  image_tag_mutability = "IMMUTABLE" # a tag can never be swapped for another image
  force_delete         = true        # lets terraform destroy remove it with images inside

  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_ecr_lifecycle_policy" "app" {
  repository = aws_ecr_repository.app.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep the last 5 images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 5
      }
      action = { type = "expire" }
    }]
  })
}
