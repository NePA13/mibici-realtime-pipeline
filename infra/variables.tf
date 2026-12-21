variable "project" {
  description = "Prefix for every resource name"
  type        = string
  default     = "mibici-pipeline"
}

variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "system_id" {
  description = "Tag added to every message so data from different bike systems never mixes"
  type        = string
  default     = "mibici-gdl"
}

variable "station_status_url" {
  description = "GBFS station_status feed (real-time availability)"
  type        = string
  default     = "https://guad.publicbikesystem.net/ube/gbfs/v1/en/station_status"
}

variable "station_info_url" {
  description = "GBFS station_information feed (names, coordinates, capacity)"
  type        = string
  default     = "https://guad.publicbikesystem.net/ube/gbfs/v1/en/station_information"
}

variable "alert_email" {
  description = "Email for empty-station alerts, alarms and the budget (empty = no email)"
  type        = string
  default     = ""
}

variable "empty_alert_minutes" {
  description = "Minutes a station must stay empty before alerting"
  type        = number
  default     = 30
}

variable "history_ttl_days" {
  description = "Days of history kept in DynamoDB"
  type        = number
  default     = 7
}

variable "monthly_budget_usd" {
  type    = number
  default = 20
}

variable "pipeline_enabled" {
  description = "false pauses the schedules (no polling) without destroying anything"
  type        = bool
  default     = true
}
