terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = "eu-central-1"
}

# ─────────────────────────────────────────────────────────────────
# IAM ROLE
# ─────────────────────────────────────────────────────────────────
resource "aws_iam_role" "submit_feedback_role" {
  name = "SubmitFeedBackFunction-role-p3p7ahbb"
  path = "/service-role/"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "lambda_basic_execution" {
  role       = aws_iam_role.submit_feedback_role.name
  policy_arn = "arn:aws:iam::677994023972:policy/service-role/AWSLambdaBasicExecutionRole-2dbf22e8-f43a-40a7-aa82-92f451672e2b"
}

resource "aws_iam_role_policy_attachment" "dynamodb_full_access" {
  role       = aws_iam_role.submit_feedback_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonDynamoDBFullAccess"
}

resource "aws_iam_role_policy" "lambda_s3_feedback_access" {
  name = "LambdaS3FeedbackAccess"
  role = aws_iam_role.submit_feedback_role.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid      = "AllowS3FeedbackBucket"
      Effect   = "Allow"
      Action   = ["s3:PutObject", "s3:GetObject"]
      Resource = "arn:aws:s3:::feedback-pdf-azeddine/*"
    }]
  })
}

resource "aws_iam_role_policy" "submit_feedback_dynamodb_access" {
  name = "SubmitFeedBackFunctionDynamoDBAccess"
  role = aws_iam_role.submit_feedback_role.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["dynamodb:PutItem"]
      Resource = "arn:aws:dynamodb:eu-central-1:677994023972:table/Feedback-Kobby"
    }]
  })
}

# ─────────────────────────────────────────────────────────────────
# LAMBDA FUNCTION
# ─────────────────────────────────────────────────────────────────
resource "aws_lambda_function" "submit_feedback" {
  function_name = "SubmitFeedBackFunction"
  role          = "arn:aws:iam::677994023972:role/service-role/SubmitFeedBackFunction-role-p3p7ahbb"
  filename      = "placeholder.zip"
  handler       = "lambda_submit_feedback_fixed.lambda_handler"
  runtime       = "python3.13"

  lifecycle {
    ignore_changes = [filename, source_code_hash]
  }

  environment {
    variables = {
      ADMIN_EMAIL = "azedine.zaaraoui@gmail.com"
      BUCKET_NAME = "feedback-pdf-azeddine"
      REGION      = "eu-central-1"
      TABLE_NAME  = "Feedback-KobbyJust"
    }
  }
}

resource "aws_lambda_permission" "apigw_invoke" {
  statement_id  = "359acf58-9fd1-5c1d-a959-edf5b507af2e"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.submit_feedback.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "arn:aws:execute-api:eu-central-1:677994023972:u6xpukujq7/*/POST/submit"
}

# ─────────────────────────────────────────────────────────────────
# DYNAMODB
# ─────────────────────────────────────────────────────────────────
resource "aws_dynamodb_table" "feedback" {
  name         = "Feedback-KobbyJust"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "Feedback_id"

  attribute {
    name = "Feedback_id"
    type = "S"
  }

  deletion_protection_enabled = false
  stream_enabled              = false
  table_class                 = "STANDARD"
  tags                        = {}

  point_in_time_recovery {
    enabled = false
  }

  ttl {
    enabled        = false
    attribute_name = "ttl"
  }
}

# ─────────────────────────────────────────────────────────────────
# API GATEWAY
# ─────────────────────────────────────────────────────────────────
resource "aws_api_gateway_rest_api" "feedback_api" {
  name = "FeedbackAPI"
}

resource "aws_api_gateway_resource" "submit" {
  rest_api_id = aws_api_gateway_rest_api.feedback_api.id
  parent_id   = aws_api_gateway_rest_api.feedback_api.root_resource_id
  path_part   = "submit"
}

resource "aws_api_gateway_method" "post_submit" {
  rest_api_id   = aws_api_gateway_rest_api.feedback_api.id
  resource_id   = aws_api_gateway_resource.submit.id
  http_method   = "POST"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "post_submit_lambda" {
  rest_api_id             = aws_api_gateway_rest_api.feedback_api.id
  resource_id             = aws_api_gateway_resource.submit.id
  http_method             = aws_api_gateway_method.post_submit.http_method
  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = aws_lambda_function.submit_feedback.invoke_arn
  content_handling        = "CONVERT_TO_TEXT"
}

resource "aws_api_gateway_stage" "prod" {
  rest_api_id   = aws_api_gateway_rest_api.feedback_api.id
  stage_name    = "prod"
  deployment_id = "8jcc2v"
}

# ─────────────────────────────────────────────────────────────────
# S3
# ─────────────────────────────────────────────────────────────────
resource "aws_s3_bucket" "feedback_pdf" {
  bucket = "feedback-pdf-azeddine"
}

resource "aws_s3_bucket" "feedback_ui" {
  bucket = "feedback-ui-app-azeddine"
}

resource "aws_s3_bucket_website_configuration" "feedback_ui" {
  bucket = aws_s3_bucket.feedback_ui.id

  index_document {
    suffix = "index.html"
  }
}

resource "aws_s3_bucket_policy" "feedback_ui_cloudfront" {
  bucket = aws_s3_bucket.feedback_ui.id

  policy = jsonencode({
    Version = "2008-10-17"
    Id      = "PolicyForCloudFrontPrivateContent"
    Statement = [{
      Sid    = "AllowCloudFrontServicePrincipal"
      Effect = "Allow"
      Principal = { Service = "cloudfront.amazonaws.com" }
      Action   = "s3:GetObject"
      Resource = "arn:aws:s3:::feedback-ui-app-azeddine/*"
      Condition = {
        ArnLike = {
          "AWS:SourceArn" = "arn:aws:cloudfront::677994023972:distribution/E1ISPTWMX6YW2C"
        }
      }
    }]
  })
}

# ─────────────────────────────────────────────────────────────────
# CLOUDFRONT
# ─────────────────────────────────────────────────────────────────
resource "aws_cloudfront_origin_access_control" "feedback_ui_oac" {
  name                              = "feedback-ui-s3-access"
  description                       = "Managed by Terraform"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

resource "aws_cloudfront_distribution" "main" {
  enabled             = true
  default_root_object = "index.html"
  is_ipv6_enabled     = true
  web_acl_id          = "arn:aws:wafv2:us-east-1:677994023972:global/webacl/CreatedByCloudFront-0eb0ea83/e53af6a1-c62f-4787-a684-f20e7ae14424"

  tags = {
    Name = "Distribution_cloud"
  }

  origin {
    domain_name              = "feedback-ui-app-azeddine.s3.eu-central-1.amazonaws.com"
    origin_id                = "feedback-ui-app-azeddine.s3.eu-central-1.amazonaws.com-mq3ngzznsxx"
    origin_access_control_id = aws_cloudfront_origin_access_control.feedback_ui_oac.id
  }

  default_cache_behavior {
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    target_origin_id       = "feedback-ui-app-azeddine.s3.eu-central-1.amazonaws.com-mq3ngzznsxx"
    viewer_protocol_policy = "redirect-to-https"
    compress               = true
    cache_policy_id        = "658327ea-f89d-4fab-a63d-7e88639e58f6"
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
  }
}

# ─────────────────────────────────────────────────────────────────
# SES
# ─────────────────────────────────────────────────────────────────
resource "aws_ses_email_identity" "sender" {
  email = "azedine.zaaraoui@gmail.com"
}
