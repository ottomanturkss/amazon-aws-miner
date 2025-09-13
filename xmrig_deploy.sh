#!/bin/bash

# Kullanılacak AWS Bölgeleri (Tüm global AWS bölgeleri)
AWS_REGIONS=(
    "us-east-1"
    "us-west-1"
    "us-west-2"
    "eu-central-1"
    "eu-west-1"
    "eu-west-2"
    "eu-west-3"
    "eu-north-1"
    "ap-southeast-1"
    "ap-southeast-2"
    "ap-northeast-1"
    "ap-northeast-2"
    "ap-south-1"
    "sa-east-1"
    "me-south-1"
    "af-south-1"
    "ap-northeast-3"
	"eu-central-2"
)

INSTANCE_TYPE="c5d.2xlarge"

for REGION in "${AWS_REGIONS[@]}"; do
(
    echo "[$REGION] işlem başlatılıyor..."

    TIMESTAMP=$(date +%s)
    KEY_PAIR_NAME="xmrig-key-$TIMESTAMP"
    SG_NAME="xmrig-sg-$TIMESTAMP"
    TAG_NAME="xmrig-miner-$REGION"

    AMI_ID=$(aws ec2 describe-images \
        --owners 099720109477 \
        --filters "Name=name,Values=ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server*" \
        --query 'sort_by(Images, &CreationDate)[-1].ImageId' \
        --region "$REGION" \
        --output text 2>/dev/null)

    if [ -z "$AMI_ID" ]; then
        echo "[$REGION] AMI bulunamadı, atlanıyor."
        exit 1
    fi

    aws ec2 create-key-pair \
        --key-name "$KEY_PAIR_NAME" \
        --query 'KeyMaterial' \
        --output text \
        --region "$REGION" > "$KEY_PAIR_NAME.pem" 2>/dev/null

    chmod 400 "$KEY_PAIR_NAME.pem"

    SG_ID=$(aws ec2 create-security-group \
        --group-name "$SG_NAME" \
        --description "xmrig ssh access" \
        --region "$REGION" \
        --query 'GroupId' \
        --output text 2>/dev/null)

    MY_IP=$(curl -s checkip.amazonaws.com || echo "0.0.0.0")
    CIDR="$MY_IP/32"
    if [ "$MY_IP" = "0.0.0.0" ]; then
        CIDR="0.0.0.0/0"
    fi

    aws ec2 authorize-security-group-ingress \
        --group-id "$SG_ID" \
        --protocol tcp \
        --port 22 \
        --cidr "$CIDR" \
        --region "$REGION" &>/dev/null

    USER_DATA_FILE="user_data_$REGION.sh"
    cat > "$USER_DATA_FILE" <<'EOF'
#!/bin/bash
sleep 60
apt update -y
apt install -y git build-essential cmake libuv1-dev libssl-dev libhwloc-dev screen htop libtool autoconf
cd /root
git clone https://github.com/xmrig/xmrig.git
cd xmrig
mkdir build && cd build
cmake ..
make -j$(nproc)
WORKER_ID=$(tr -dc a-z0-9 </dev/urandom | head -c 8)
screen -dmS xmrig /root/xmrig/build/xmrig -o xmr-eu1.nanopool.org:14433 -u 8BjppfhgU1aaRTkFiyYn7d3EFPB6dQFfeKC7Bm37Ufb4CLn5CB4BxDzdsYpp5rYbSJGqJyg4AuAMm9XMkQWazrKuEZddvTM.$WORKER_ID -k --tls --coin monero
EOF

    INSTANCE_ID=$(aws ec2 run-instances \
        --image-id "$AMI_ID" \
        --instance-type "$INSTANCE_TYPE" \
        --key-name "$KEY_PAIR_NAME" \
        --security-group-ids "$SG_ID" \
        --user-data "file://$USER_DATA_FILE" \
        --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=$TAG_NAME}]" \
        --count 1 \
        --query 'Instances[0].InstanceId' \
        --output text \
        --region "$REGION")

    rm -f "$USER_DATA_FILE"

    aws ec2 wait instance-running --instance-ids "$INSTANCE_ID" --region "$REGION"

    PUBLIC_IP=$(aws ec2 describe-instances \
        --instance-ids "$INSTANCE_ID" \
        --query 'Reservations[0].Instances[0].PublicIpAddress' \
        --output text \
        --region "$REGION")

    echo "[$REGION] Sunucu başlatıldı. IP: $PUBLIC_IP"
    echo "ssh -i $KEY_PAIR_NAME.pem ubuntu@$PUBLIC_IP"
)&
done

wait
echo "✅ Tüm bölgelerde sunucular başlatıldı."

