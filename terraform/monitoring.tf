resource "aws_cloudwatch_log_group" "app" {
  #checkov:skip=CKV_AWS_158:Logs are encrypted by default; a KMS key costs extra
  #checkov:skip=CKV_AWS_338:Two weeks is plenty for a learning project
  name              = "/${var.project}"
  retention_in_days = 14
}

resource "aws_sns_topic" "alerts" {
  #checkov:skip=CKV_AWS_26:Alerts hold no sensitive data; a KMS key costs extra
  name = "${var.project}-alerts"
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# The server checks /health every minute and reports 1 (healthy) or 0 (down).
# Silence counts as down, so a dead server also triggers the alert.
resource "aws_cloudwatch_metric_alarm" "app_down" {
  alarm_name          = "${var.project}-down"
  alarm_description   = "The app has failed its health check for 3 minutes"
  namespace           = "SecureStatusApi"
  metric_name         = "Healthy"
  statistic           = "Minimum"
  period              = 60
  evaluation_periods  = 3
  comparison_operator = "LessThanThreshold"
  threshold           = 1
  treat_missing_data  = "breaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]
}
