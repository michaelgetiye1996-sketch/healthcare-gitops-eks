variable "my_ip_cidr" {
  description = "Your public IP in CIDR form (x.x.x.x/32) - only this IP can reach the EKS API"
  type        = string
}
