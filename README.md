# Multi-Region EC2 Deployer (safe / generic)

> **Important:** This repository contains a multi-region EC2 deployment script. It is intended **only** for legitimate system administration, testing, or deployment tasks (for example: provisioning test servers, running CI agents, deploying internal tools). **It must not be used to deploy cryptocurrency miners or other workloads that violate your cloud provider's Terms of Service.** Using cloud resources for mining can result in suspension, billing penalties, and legal/account issues.

## What this repo contains

- `xmrig_deploy.sh` — a multi-region EC2 instance provisioning script (original name preserved). **THIS SCRIPT currently contains mining-related user-data in the version you provided.** Before using in any environment, replace the user-data block with a safe, legitimate initialization script for your workload. Example user-data in this README installs `nginx` (safe example).

> **Recommendation:** Rename the script to `multi_region_deploy.sh` if you will not use it for mining, to avoid confusion.

## What the script does (generic summary)

- Iterates a list of AWS regions.
- Finds the latest Ubuntu 22.04 AMI in each region.
- Creates an EC2 key-pair per region and saves it locally (PEM files).
- Creates a security group allowing SSH from your IP by default.
- Launches one EC2 instance per region using the provided instance type.
- Prints the SSH command for each launched instance.

## Prerequisites

1. **AWS account** with permissions to create EC2 instances, key pairs, and security groups.
2. **AWS CLI v2** installed and configured (`aws configure`) with credentials and a default region.
   - Installation: https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html
3. `jq`, `curl`, and standard Unix tools (`bash`, `chmod`, `scp`) installed locally.
   - On Ubuntu/Debian: `sudo apt update && sudo apt install -y jq curl`
4. Sufficient account quota and budget to run the chosen instance types. Be careful — this script can create **many** instances across regions and quickly rack up charges.

## Important safety & policy notes

- **Do not use this script to deploy cryptocurrency miners or other workloads that violate AWS or third-party terms.**
- Always monitor your AWS bill and set limits/alerts.
- Clean up resources you don't need (`terminate-instances`, `delete-key-pairs`, `delete-security-groups`) to avoid ongoing charges.
- Use small, inexpensive instance types for testing (e.g., `t3.micro`) rather than high-cost instances.

## Minimal IAM permissions

Below is a recommended minimal policy (JSON) for the AWS credentials used by this script. This policy is intentionally broad enough for the script's operations — adapt and restrict it as needed for your security posture.

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "EC2Describe",
      "Effect": "Allow",
      "Action": [
        "ec2:DescribeImages",
        "ec2:DescribeInstances",
        "ec2:DescribeKeyPairs",
        "ec2:DescribeSecurityGroups",
        "ec2:DescribeRegions"
      ],
      "Resource": "*"
    },
    {
      "Sid": "EC2ManageKeysAndSGandInstances",
      "Effect": "Allow",
      "Action": [
        "ec2:CreateKeyPair",
        "ec2:DeleteKeyPair",
        "ec2:CreateSecurityGroup",
        "ec2:AuthorizeSecurityGroupIngress",
        "ec2:RevokeSecurityGroupIngress",
        "ec2:DeleteSecurityGroup",
        "ec2:RunInstances",
        "ec2:TerminateInstances",
        "ec2:CreateTags"
      ],
      "Resource": "*"
    }
  ]
}
