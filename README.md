# Windows Server Provisioning — From Manual Clicks to Full Automation

Automated Windows Server provisioning on AWS using Terraform, PowerShell DSC, and Ansible. Covers EC2 provisioning, IIS setup, Active Directory, security hardening (CIS-aligned), and CloudWatch monitoring — all wired into a GitHub Actions CI/CD pipeline.

## Architecture

```
GitHub Actions
      │
      ├── Terraform ──────────────────────────────────────────────┐
      │     ├── AWS VPC + Subnets                                  │
      │     ├── Security Groups (RDP/WinRM restricted)             │
      │     ├── IAM Role (SSM + CloudWatch)                        │
      │     ├── EC2 Windows Server 2022                            │
      │     └── user_data.ps1 (bootstrap: WinRM, Choco, SSM)      │
      │                                                            ▼
      └── Ansible (WinRM/HTTPS) ──────────────────────── Windows Server
              ├── windows-baseline role                      │
              │     ├── Security baseline                    ├── IIS (optional)
              │     ├── Firewall hardening                   ├── AD DC (optional)
              │     └── Common tools                         ├── CloudWatch Agent
              ├── iis role (web servers)                     └── SSM Agent
              └── monitoring role (CloudWatch)
```

## Repository Structure

```
Windows-server-provisioning/
├── terraform/
│   ├── main.tf           # VPC, EC2, SG, IAM, EIP
│   ├── variables.tf      # All configurable parameters
│   ├── outputs.tf        # IPs, IDs, RDP command
│   ├── versions.tf       # Provider version constraints
│   └── userdata.ps1      # Bootstrap: WinRM, Chocolatey, SSM, hostname
├── powershell/
│   ├── dsc/
│   │   ├── BaselineConfig.ps1    # DSC — services, registry, TLS, time sync
│   │   ├── WebServerConfig.ps1   # DSC — IIS install + hardening
│   │   └── ADConfig.ps1          # DSC — Active Directory DC promotion
│   └── setup/
│       ├── Install-IIS.ps1       # IIS install, SSL, response header removal
│       ├── Configure-Firewall.ps1 # Block-all-inbound baseline + allow rules
│       ├── Set-SecurityBaseline.ps1 # SMBv1, TLS, audit policy, lockout, Defender
│       └── Get-ServerHealth.ps1  # CPU/memory/disk/service report (JSON or console)
├── ansible/
│   ├── ansible.cfg
│   ├── inventory/hosts.yml       # WinRM HTTPS inventory (creds from env vars)
│   ├── playbooks/
│   │   ├── provision.yml         # Full baseline + monitoring
│   │   ├── iis-setup.yml         # IIS install + deploy placeholder page
│   │   └── security-hardening.yml # SMBv1, TLS, firewall, Defender
│   └── roles/
│       ├── windows-baseline/     # Scripts, Chocolatey, security baseline
│       ├── iis/                  # IIS features + W3SVC
│       └── monitoring/           # CloudWatch Agent + SSM
└── .github/workflows/
    └── deploy.yml                # Terraform validate → provision → Ansible configure
```

## Quick Start

### Prerequisites
- AWS CLI configured
- Terraform >= 1.5.0
- Ansible + `pywinrm` (`pip install ansible pywinrm`)

### 1. Provision infrastructure

```bash
cd terraform
terraform init
terraform apply \
  -var="public_key=$(cat ~/.ssh/id_rsa.pub)" \
  -var="admin_password=YourSecureP@ssword1"
```

### 2. Wait for bootstrap (~3 min), then configure with Ansible

```bash
export WIN_SERVER_IP=$(cd terraform && terraform output -raw public_ips | tr -d '[]"')
export WIN_ADMIN_PASSWORD="YourSecureP@ssword1"

cd ansible
ansible-playbook playbooks/provision.yml
ansible-playbook playbooks/security-hardening.yml
```

### 3. Deploy IIS (web servers only)

```bash
ansible-playbook playbooks/iis-setup.yml
```

### 4. Run health check

```bash
ansible windows_servers -m ansible.windows.win_shell \
  -a "C:\Scripts\Get-ServerHealth.ps1 -OutputJson" | python3 -m json.tool
```

## CI/CD Pipeline

| Stage | Trigger | Action |
|-------|---------|--------|
| Validate | All PRs | `terraform validate`, `terraform fmt`, `ansible-lint` |
| Provision | Push to `main` | `terraform apply` — creates EC2 + networking |
| Configure | After provision | Ansible baseline + security hardening |

### Required GitHub Secrets

| Secret | Description |
|--------|-------------|
| `AWS_ACCESS_KEY_ID` | AWS access key |
| `AWS_SECRET_ACCESS_KEY` | AWS secret key |
| `WIN_SERVER_PUBLIC_KEY` | SSH public key for EC2 key pair |
| `WIN_ADMIN_PASSWORD` | Windows Administrator password |

## Security Controls Applied

| Control | Implementation |
|---------|---------------|
| SMBv1 disabled | PowerShell + DSC registry keys |
| TLS 1.0/1.1 disabled | SCHANNEL registry hardening |
| Firewall block-all inbound | `Set-NetFirewallProfile` |
| Account lockout (5 attempts) | `net accounts` policy |
| Password min length 14 | Group policy |
| Audit logging | `auditpol` — all categories |
| Windows Defender enabled | `Set-MpPreference` |
| Server headers removed | IIS response filtering |
| CloudWatch logs | System + Security event logs |
| SSM access | IAM role (no open SSH/RDP needed) |

## Customisation

| Variable | Default | Description |
|----------|---------|-------------|
| `windows_version` | `2022` | Windows Server version |
| `instance_type` | `t3.large` | EC2 instance type |
| `instance_count` | `1` | Number of servers |
| `root_volume_size` | `60` | EBS volume size (GB) |
| `allowed_rdp_cidrs` | `10.0.0.0/8` | CIDRs allowed to RDP |
