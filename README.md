# Terraform + Ansible AWS Deployment Lab

A hands-on DevOps project that provisions AWS infrastructure with Terraform and uses Ansible to configure an EC2 instance and deploy a multi-container application with Docker Compose.

The project uses the **Voting App** example from [kodekloudhub/example-voting-app](https://github.com/kodekloudhub/example-voting-app). Users can vote for cats or dogs, while a separate page displays the results.

## Overview

The goal of this project is to practice infrastructure provisioning and configuration management by automating the deployment of an application on AWS.

The deployment workflow is divided into two stages:

- **Terraform:** Provisions the AWS infrastructure and EC2 instance.
- **Ansible:** Connects to the instance, installs Docker Engine and Docker Compose, deploys the application, and verifies the deployment.

## Architecture

The infrastructure currently consists of:

- An AWS VPC (`10.0.0.0/16`).
- A public subnet (`10.0.1.0/24`).
- An Internet Gateway and a public route table.
- A security group controlling inbound and outbound traffic.
- An Ubuntu 24.04 EC2 instance (`t3.small`).
- An AWS EC2 key pair created from a locally generated SSH public key.

Ansible uses an AWS plugin to discover the EC2 instance's public IP address.

### Application services

The Voting App runs as five Docker Compose services:

| Service | Purpose |
|---|---|
| `vote` | Web interface for submitting votes |
| `result` | Web interface for viewing results |
| `worker` | Processes submitted votes |
| `redis` | Stores incoming votes |
| `db` | PostgreSQL database |

The application exposes two public endpoints:

- Voting interface: `http://<EC2_PUBLIC_IP>:8080`
- Results interface: `http://<EC2_PUBLIC_IP>:8081`

## Repository Structure

```text
.
├── ansible/
│   ├── inventory/
│   │   └── aws_ec2.yml
│   └── playbooks/
│       ├── 01-docker.yaml
│       ├── 02-voting-app.yaml
│       └── 03-verify.yaml
├── terraform/
│   ├── main.tf
│   ├── outputs.tf
│   ├── variables.tf
│   └── terraform.tfvars.example
├── .gitignore
└── ansible.cfg
```

Local configuration files, Terraform state, and private SSH keys are intentionally excluded from version control.

## Prerequisites

Make sure the following tools are installed on your local machine:

- [Terraform](https://developer.hashicorp.com/terraform/install)
- [Ansible](https://docs.ansible.com/ansible/latest/installation_guide/intro_installation.html)
- [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html)
- OpenSSH client
- An AWS account with permissions to create the required resources.

Configure your AWS credentials before running Terraform:

```bash
aws configure
```

The project expects an SSH key pair to be available locally. For example:

```bash
ssh-keygen -t ed25519 -f ~/.ssh/terraform-lab
```

Terraform uses the public key (`~/.ssh/terraform-lab.pub`) to create the EC2 key pair, while Ansible uses the private key to connect to the instance.

#### AWS CLI profile configuration

The dynamic EC2 inventory uses the `amazon.aws.aws_ec2` plugin and requires an AWS CLI profile named `ansible-process`.

This profile uses `credential_process` to retrieve credentials from the existing `default` profile. Add the following configuration to your local AWS shared config file (`~/.aws/config`):

```ini
[profile ansible-process]
credential_process = aws configure export-credentials --profile default --format process
```

Make sure your `default` profile is already configured and authenticated.

The AWS region is defined separately in `ansible/inventory/aws_ec2.yml`, under the `regions` setting. It does not need to be duplicated in the `ansible-process` profile.

## Deployment

### 1. Configure Terraform

Create your local variables file:

```bash
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
```

Edit `terraform.tfvars` and provide the required values:

- `aws_region`: AWS region where resources will be created.
- `public_key_path`: Path to your SSH public key.
- `ssh_cidr`: Your public IP address in CIDR notation (for example, `203.0.113.10/32`).
- `aws_profile`: AWS CLI profile to use, if different from `default`.

Review the remaining variables and their defaults in `terraform/variables.tf`.

### 2. Provision the infrastructure

Initialize Terraform:

```bash
terraform -chdir=terraform init
```

Review the proposed changes:

```bash
terraform -chdir=terraform plan
```

Apply the configuration:

```bash
terraform -chdir=terraform apply
```

Retrieve the instance's public IP:

```bash
terraform -chdir=terraform output public_ip
```

### 3. Configure the Ansible inventory

The project includes a dynamic AWS EC2 inventory configuration at `ansible/inventory/aws_ec2.yml`.

The `amazon.aws.aws_ec2` plugin queries AWS and automatically discovers running EC2 instances matching the project tag (`Project: terraform-ansible-lab`).

Make sure the following requirements are met before proceeding:

- The `amazon.aws` Ansible collection is installed.
- The local AWS CLI profile `ansible-process` is configured as described in the prerequisites.
- The EC2 instance is running and has the expected project tag.

Verify that Ansible can discover the instance:

```bash
ansible-inventory --graph
```

The discovered EC2 instance should appear under the `aws_ec2` inventory group.

### 4. Register the SSH host key

Before running Ansible for the first time, manually connect to the EC2 instance:

```bash
ssh -i ~/.ssh/terraform-lab ubuntu@<EC2_PUBLIC_IP>
```

On the first connection, SSH will ask whether you trust the server's host key. Verify the fingerprint when possible, then accept it if it matches the expected server identity.

This registers the host key in your local `~/.ssh/known_hosts` file.

**Security note:** SSH host key checking should not be disabled just to avoid this initial connection issue. Disabling it removes an important server-identity verification mechanism and can expose the connection to man-in-the-middle (MITM) attacks or IP spoofing scenarios. Manually establishing the first SSH connection is the recommended approach for this lab.

Once connected, you can exit the SSH session:

```bash
exit
```

### 5. Run the Ansible playbooks

The playbooks should be executed in the following order.

Install Docker Engine and Docker Compose:

```bash
ansible-playbook ansible/playbooks/01-docker.yaml
```

Clone and deploy the Voting App:

```bash
ansible-playbook ansible/playbooks/02-voting-app.yaml
```

Verify the deployment:

```bash
ansible-playbook ansible/playbooks/03-verify.yaml
```

The verification playbook checks that all five services are running, that the Redis and PostgreSQL containers are healthy, and that both web interfaces return HTTP 200 responses.

### 6. Access the application

Open the following addresses in your browser, replacing the placeholder with the EC2 public IP:

- **Voting:** `http://<EC2_PUBLIC_IP>:8080`
- **Results:** `http://<EC2_PUBLIC_IP>:8081`

Submit votes through the voting interface and check that the results page reflects them.

## Cleanup

When finished, destroy the infrastructure to avoid unnecessary AWS charges:

```bash
terraform -chdir=terraform destroy
```

Review the proposed destruction before confirming it.

## Security Considerations

This project is a learning environment, not a production-ready deployment.

- SSH access is restricted to the CIDR address configured in `ssh_cidr`.
- The private SSH key remains on the local machine and must never be committed.
- Terraform state and local `.tfvars` files are excluded from version control.
- The voting and results interfaces are publicly accessible over HTTP.
- The application does not currently implement HTTPS or authentication.

The security group should be reviewed before deploying this configuration in any environment beyond the lab.

## Known Limitations and Future Improvements

The current implementation successfully provisions the infrastructure, deploys the application, and verifies its availability. There are still several areas worth improving:

- ~~**Dynamic inventory performance:** Investigate alternatives to the current Terraform state inventory plugin and reduce inventory initialization time~~
- ~~**Idempotent application deployment:** Replace the generic `command` invocation for Docker Compose with a dedicated Ansible module such as `community.docker.docker_compose_v2`.~~
- **Health checks:** Expand application-level health verification and improve failure reporting.
- **Observability:** Improve deployment logs and make troubleshooting easier.

These improvements will be implemented incrementally as the project evolves.
