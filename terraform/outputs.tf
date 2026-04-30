output "instance_ids" {
  value = aws_instance.windows_server[*].id
}

output "public_ips" {
  value = aws_eip.windows_eip[*].public_ip
}

output "private_ips" {
  value = aws_instance.windows_server[*].private_ip
}

output "ami_id" {
  value       = data.aws_ami.windows.id
  description = "AMI used for Windows Server"
}

output "vpc_id" {
  value = aws_vpc.main.id
}

output "rdp_connection" {
  value = [for ip in aws_eip.windows_eip[*].public_ip : "mstsc /v:${ip}"]
}
