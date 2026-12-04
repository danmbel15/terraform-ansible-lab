variable "aws_region" {
  description = "The AWS region resources will be created in"
  type        = string
}

variable "availability_zones" {
  description = "Suffix of the availability zones to use for procuring resources"
  type        = list(string)
  default     = ["a"]
}

variable "aws_profile" {
  description = "The AWS profile used to authenticate with AWS"
  type        = string
  default     = "default"
}

variable "public_key_path" {
  description = "Path to the public key that will be used to connect to the EC2 instance through SSH"
  type        = string
}

variable "ssh_cidr" {
  description = "The CIDR block that will be allowed to connect to the EC2 instance through SSH"
  type        = string
}

variable "instance_type" {
  description = "The type of EC2 instance to create"
  type        = string
  default     = "t3.small"
}

variable "instance_name" {
  description = "The name of the EC2 instance to be created"
  type        = string
  default     = "voting-app"
}