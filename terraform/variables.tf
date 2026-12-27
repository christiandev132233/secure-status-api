variable "region" {
  description = "AWS region (eu-west-1 is Ireland)"
  type        = string
  default     = "eu-west-1"
}

variable "project" {
  description = "Name used for every resource"
  type        = string
  default     = "secure-status-api"
}

variable "my_ip_cidr" {
  description = "Your public IP with /32 on the end. Only this address can open the app."
  type        = string

  validation {
    condition     = can(cidrhost(var.my_ip_cidr, 0)) && endswith(var.my_ip_cidr, "/32")
    error_message = "Use one IPv4 address followed by /32, for example 203.0.113.10/32."
  }
}

variable "alert_email" {
  description = "Where to send the 'app is down' alert"
  type        = string
}

variable "github_sub_prefix" {
  description = "Your repository's OIDC identity. GUIDE.md stage 4 has the command that prints it."
  type        = string

  validation {
    condition     = can(regex("^repo:[^*/]+/[^*/:]+$", var.github_sub_prefix))
    error_message = "It must look like repo:owner@123/name@456, with no wildcards."
  }
}
