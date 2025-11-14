#!/bin/bash

# Initial VPS Setup Script
# Run this once on a fresh VPS to set up the entire infrastructure
# Usage: ./setup-vps.sh

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

# Color output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m'

echo "======================================"
echo -e "${BLUE}Dolibarr Pipeline - VPS Setup${NC}"
echo "======================================"
echo ""
echo "This script will set up:"
echo "  - Docker & Docker Compose"
echo "  - Nginx Proxy Manager"
echo "  - n8n Automation"
echo "  - All Dolibarr environments"
echo ""
read -p "Continue? (yes/no): " CONFIRM
if [ "$CONFIRM" != "yes" ]; then
    echo "Setup cancelled"
    exit 0
fi

# Step 1: Check if Docker is installed
echo ""
echo -e "${GREEN}[1/7] Checking Docker installation...${NC}"
if ! command -v docker &> /dev/null; then
    echo -e "${YELLOW}Docker not found. Installing...${NC}"
    curl -fsSL https://get.docker.com -o get-docker.sh
    sh get-docker.sh
    rm get-docker.sh
    echo -e "${GREEN}✓ Docker installed${NC}"
else
    echo -e "${GREEN}✓ Docker already installed${NC}"
fi

# Step 2: Check Docker Compose
echo ""
echo -e "${GREEN}[2/7] Checking Docker Compose...${NC}"
if ! command -v docker-compose &> /dev/null; then
    echo -e "${YELLOW}Docker Compose not found. Installing...${NC}"
    DOCKER_COMPOSE_VERSION="v2.24.0"
    curl -L "https://github.com/docker/compose/releases/download/${DOCKER_COMPOSE_VERSION}/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
    chmod +x /usr/local/bin/docker-compose
    echo -e "${GREEN}✓ Docker Compose installed${NC}"
else
    echo -e "${GREEN}✓ Docker Compose already installed${NC}"
fi

# Step 3: Create proxy network
echo ""
echo -e "${GREEN}[3/7] Creating Docker proxy network...${NC}"
if ! docker network ls | grep -q "proxy-network"; then
    docker network create proxy-network
    echo -e "${GREEN}✓ Network created${NC}"
else
    echo -e "${GREEN}✓ Network already exists${NC}"
fi

# Step 4: Setup Nginx Proxy Manager
echo ""
echo -e "${GREEN}[4/7] Setting up Nginx Proxy Manager...${NC}"
cd "${PROJECT_ROOT}/docker/nginx-proxy-manager"
docker-compose up -d
echo -e "${GREEN}✓ Nginx Proxy Manager started${NC}"
echo ""
echo -e "${YELLOW}IMPORTANT: Configure Nginx Proxy Manager${NC}"
echo "  1. Access: http://YOUR_VPS_IP:81"
echo "  2. Default credentials:"
echo "     Email: admin@example.com"
echo "     Password: changeme"
echo "  3. Change password immediately!"
echo ""
read -p "Press Enter when Nginx Proxy Manager is configured..."

# Step 5: Setup n8n
echo ""
echo -e "${GREEN}[5/7] Setting up n8n...${NC}"
read -p "Enter n8n password: " N8N_PASSWORD
read -p "Enter n8n domain (e.g., n8n.yourdomain.de): " N8N_HOST

cat > "${PROJECT_ROOT}/docker/n8n/.env" << EOF
N8N_USER=admin
N8N_PASSWORD=${N8N_PASSWORD}
N8N_HOST=${N8N_HOST}
EOF

cd "${PROJECT_ROOT}/docker/n8n"
docker-compose up -d
echo -e "${GREEN}✓ n8n started${NC}"
echo ""
echo "Configure n8n in Nginx Proxy Manager:"
echo "  - Domain: ${N8N_HOST}"
echo "  - Forward to: n8n:5678"
echo "  - Enable SSL"
echo ""
read -p "Press Enter when n8n is configured..."

# Step 6: Setup environment configs
echo ""
echo -e "${GREEN}[6/7] Setting up environment configurations...${NC}"
for ENV in dev int prod; do
    if [ ! -f "${PROJECT_ROOT}/configs/${ENV}/.env" ]; then
        echo "Setting up ${ENV} environment..."
        cp "${PROJECT_ROOT}/configs/${ENV}/.env.example" "${PROJECT_ROOT}/configs/${ENV}/.env"
        echo -e "${YELLOW}Please edit: configs/${ENV}/.env${NC}"
    else
        echo -e "${GREEN}✓ ${ENV} config already exists${NC}"
    fi
done

echo ""
echo -e "${YELLOW}IMPORTANT: Edit all .env files with your actual values!${NC}"
read -p "Press Enter when all .env files are configured..."

# Step 7: Deploy environments
echo ""
echo -e "${GREEN}[7/7] Deploying environments...${NC}"
read -p "Deploy dev environment now? (yes/no): " DEPLOY_DEV
if [ "$DEPLOY_DEV" = "yes" ]; then
    "${SCRIPT_DIR}/deploy.sh" dev --skip-migrations
fi

read -p "Deploy int environment now? (yes/no): " DEPLOY_INT
if [ "$DEPLOY_INT" = "yes" ]; then
    "${SCRIPT_DIR}/deploy.sh" int --skip-migrations
fi

echo ""
echo "======================================"
echo -e "${GREEN}✓ Setup completed!${NC}"
echo "======================================"
echo ""
echo "Next steps:"
echo "  1. Configure domains in Nginx Proxy Manager:"
echo "     - dev.dolibarr.yourdomain.de → dolibarr-dev-app:80"
echo "     - int.dolibarr.yourdomain.de → dolibarr-int-app:80"
echo "     - dolibarr.yourdomain.de → dolibarr-prod-app:80"
echo ""
echo "  2. Setup GitHub Actions:"
echo "     - Add repository secrets (see docs/GITHUB_SETUP.md)"
echo "     - Push code to trigger deployments"
echo ""
echo "  3. Setup n8n workflows:"
echo "     - Import workflows from docs/n8n-workflows/"
echo "     - Configure webhook URLs"
echo ""
echo "  4. Deploy production when ready:"
echo "     ./scripts/deploy.sh prod"
echo ""
echo "Documentation: README.md"
