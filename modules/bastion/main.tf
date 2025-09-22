data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_instance" "bastion" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = var.instance_type
  key_name              = var.key_name
  subnet_id             = var.public_subnet_id
  vpc_security_group_ids = [var.bastion_security_group_id]

  associate_public_ip_address = true

  user_data = <<-EOF
              #!/bin/bash
              yum update -y
              yum install -y postgresql15

              # Create a script to connect to RDS
              cat > /home/ec2-user/connect-to-rds.sh << 'SCRIPT'
              #!/bin/bash
              echo "Usage: ./connect-to-rds.sh <rds-endpoint> <database-name> <username>"
              echo "Example: ./connect-to-rds.sh mydb.cluster-xyz.us-west-2.rds.amazonaws.com texaudb postgres"

              if [ $# -eq 3 ]; then
                  psql -h $1 -d $2 -U $3
              fi
              SCRIPT

              chmod +x /home/ec2-user/connect-to-rds.sh
              chown ec2-user:ec2-user /home/ec2-user/connect-to-rds.sh
              EOF

  tags = {
    Name        = "${var.project_name}-${var.environment}-bastion"
    Environment = var.environment
    Project     = var.project_name
    Role        = "Bastion"
  }

  lifecycle {
    create_before_destroy = true
  }
}