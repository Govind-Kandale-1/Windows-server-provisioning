variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
  default     = "win-server"
}

variable "environment" {
  description = "Environment (dev, staging, prod)"
  type        = string
  default     = "dev"
}

variable "windows_version" {
  description = "Windows Server version (2019 or 2022)"
  type        = string
  default     = "2022"
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.large"
}

variable "instance_count" {
  description = "Number of Windows Server instances"
  type        = number
  default     = 1
}

variable "root_volume_size" {
  description = "Root EBS volume size in GB"
  type        = number
  default     = 60
}

variable "vpc_cidr" {
  description = "VPC CIDR block"
  type        = string
  default     = "10.10.0.0/16"
}

variable "public_subnet_cidr" {
  description = "Public subnet CIDR"
  type        = string
  default     = "10.10.1.0/24"
}

variable "private_subnet_cidr" {
  description = "Private subnet CIDR"
  type        = string
  default     = "10.10.2.0/24"
}

variable "allowed_rdp_cidrs" {
  description = "CIDR blocks allowed to RDP/WinRM into the server"
  type        = list(string)
  default     = ["10.0.0.0/8"]
}

variable "public_key" {
  description = "SSH public key for the key pair"
  type        = string
  sensitive   = true
}

variable "admin_password" {
  description = "Windows Administrator password"
  type        = string
  sensitive   = true
}
