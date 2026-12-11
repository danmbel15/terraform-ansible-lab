provider "aws" {
  region  = var.aws_region
  profile = var.aws_profile
}


resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16" # Assigns all addresses under 10.0.xxx.xxx to the VPC
  enable_dns_hostnames = true
  enable_dns_support   = true
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  availability_zone       = "${var.aws_region}${var.availability_zones[0]}"
  map_public_ip_on_launch = true
  cidr_block              = "10.0.1.0/24" # Assigns all addresses under 10.0.1.xxx to the subnet
}

# Creates an internet gateway and links it to the VPC through its ID
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id

}

# Creates a routing table that will route any less specific traffic to the internet gateway
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }
}

# Associates the 'public' subnet to the routing table above
resource "aws_route_table_association" "public" {
  route_table_id = aws_route_table.public.id
  subnet_id      = aws_subnet.public.id
}

resource "aws_security_group" "web" {
  vpc_id = aws_vpc.main.id
  ingress { # ssh access from my IP address
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["${var.ssh_cidr}"]
  }
  ingress { # Allows inbound traffic on port 8080 for vote input
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress { # Allows inbound traffic on port 8081 for results viewing
    from_port   = 8081
    to_port     = 8081
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress { # allows all outbound traffic
    from_port   = 0
    to_port     = 0
    protocol    = -1
    cidr_blocks = ["0.0.0.0/0"]
  }
}

data "aws_ami" "ubuntu" {
  most_recent = true
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
  owners = ["099720109477"]
}

resource "aws_instance" "app_server" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.web.id]
  key_name               = aws_key_pair.ssh.key_name
  tags = {
    Name    = var.instance_name
    Project = "terraform-ansible-lab"
  }
}

resource "aws_key_pair" "ssh" {
  key_name   = "terraform-lab"
  public_key = file(pathexpand(var.public_key_path))
}