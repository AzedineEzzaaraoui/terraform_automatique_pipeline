#!/bin/bash
# ═══════════════════════════════════════════════════════════════
# SCRIPT D'IMPORT TERRAFORM - Feedback App (eu-central-1)
# Compte AWS : 677994023972
# ═══════════════════════════════════════════════════════════════
set -e
export AWS_PAGER=""

echo ""
echo "╔══════════════════════════════════════════════════════════╗"
echo "║         TERRAFORM IMPORT - Feedback App                 ║"
echo "╚══════════════════════════════════════════════════════════╝"
echo ""

# ─── Init ────────────────────────────────────────────────────────
echo ">>> [1/10] terraform init"
terraform init

# ─── IAM Role ────────────────────────────────────────────────────
echo ""
echo ">>> [2/10] Import IAM Role"
terraform import aws_iam_role.submit_feedback_role SubmitFeedBackFunction-role-p3p7ahbb

# ─── IAM Managed Policy Attachments ─────────────────────────────
echo ""
echo ">>> [3/10] Import IAM Policy Attachments"
terraform import aws_iam_role_policy_attachment.lambda_basic_execution \
  "SubmitFeedBackFunction-role-p3p7ahbb/arn:aws:iam::677994023972:policy/service-role/AWSLambdaBasicExecutionRole-2dbf22e8-f43a-40a7-aa82-92f451672e2b"

terraform import aws_iam_role_policy_attachment.dynamodb_full_access \
  "SubmitFeedBackFunction-role-p3p7ahbb/arn:aws:iam::aws:policy/AmazonDynamoDBFullAccess"

# ─── IAM Inline Policies ─────────────────────────────────────────
echo ""
echo ">>> [4/10] Import IAM Inline Policies"
terraform import aws_iam_role_policy.lambda_s3_feedback_access \
  "SubmitFeedBackFunction-role-p3p7ahbb:LambdaS3FeedbackAccess"

terraform import aws_iam_role_policy.submit_feedback_dynamodb_access \
  "SubmitFeedBackFunction-role-p3p7ahbb:SubmitFeedBackFunctionDynamoDBAccess"

# ─── Lambda ──────────────────────────────────────────────────────
echo ""
echo ">>> [5/10] Import Lambda Function"
terraform import aws_lambda_function.submit_feedback SubmitFeedBackFunction

echo ""
echo ">>> Import Lambda Permission (API Gateway)"
terraform import aws_lambda_permission.apigw_invoke \
  "SubmitFeedBackFunction/359acf58-9fd1-5c1d-a959-edf5b507af2e"

# ─── DynamoDB ────────────────────────────────────────────────────
echo ""
echo ">>> [6/10] Import DynamoDB Table"
terraform import aws_dynamodb_table.feedback Feedback-KobbyJust

# ─── API Gateway ─────────────────────────────────────────────────
echo ""
echo ">>> [7/10] Import API Gateway REST API"
terraform import aws_api_gateway_rest_api.feedback_api u6xpukujq7

echo ""
echo ">>> Import API Gateway Resource /submit"
terraform import aws_api_gateway_resource.submit "u6xpukujq7/ayelbl"

echo ""
echo ">>> Import API Gateway Method POST /submit"
terraform import aws_api_gateway_method.post_submit "u6xpukujq7/ayelbl/POST"

echo ""
echo ">>> Import API Gateway Integration"
terraform import aws_api_gateway_integration.post_submit_lambda "u6xpukujq7/ayelbl/POST"

# Pour le stage : récupère d'abord le nom du stage
echo ""
echo ">>> Récupération du stage API Gateway..."
STAGE_NAME=$(aws apigateway get-stages --rest-api-id u6xpukujq7 \
  --query "item[0].stageName" --output text 2>/dev/null || echo "")

if [ -n "$STAGE_NAME" ] && [ "$STAGE_NAME" != "None" ]; then
  echo ">>> Import API Gateway Stage: $STAGE_NAME"
  terraform import aws_api_gateway_stage.prod "u6xpukujq7/$STAGE_NAME"
else
  echo "⚠️  Aucun stage trouvé - à importer manuellement"
fi

# ─── S3 ──────────────────────────────────────────────────────────
echo ""
echo ">>> [8/10] Import S3 Buckets"
terraform import aws_s3_bucket.feedback_pdf feedback-pdf-azeddine
terraform import aws_s3_bucket.feedback_ui feedback-ui-app-azeddine

echo ""
echo ">>> Import S3 Website Config"
terraform import aws_s3_bucket_website_configuration.feedback_ui feedback-ui-app-azeddine

echo ""
echo ">>> Import S3 Bucket Policy (CloudFront OAC)"
terraform import aws_s3_bucket_policy.feedback_ui_cloudfront feedback-ui-app-azeddine

# ─── CloudFront OAC ──────────────────────────────────────────────
echo ""
echo ">>> [9/10] Import CloudFront OAC"
terraform import aws_cloudfront_origin_access_control.feedback_ui_oac E2APYQ1MRMPNM0

echo ""
echo ">>> Import CloudFront Distribution"
terraform import aws_cloudfront_distribution.main E1ISPTWMX6YW2C

# ─── SES ─────────────────────────────────────────────────────────
echo ""
echo ">>> [10/10] Import SES Email Identity"
terraform import aws_ses_email_identity.sender azedine.zaaraoui@gmail.com

# ─── Résumé ──────────────────────────────────────────────────────
echo ""
echo "╔══════════════════════════════════════════════════════════╗"
echo "║  ✅ Import terminé !                                     ║"
echo "║                                                          ║"
echo "║  Étapes suivantes :                                      ║"
echo "║  1. terraform plan  → corriger les diffs dans main.tf   ║"
echo "║  2. terraform state show <resource> → voir config réelle ║"
echo "║  3. terraform plan  → viser 0 changes avant destroy     ║"
echo "╚══════════════════════════════════════════════════════════╝"