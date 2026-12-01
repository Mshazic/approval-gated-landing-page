#!/usr/bin/env bash
set -euo pipefail

echo "Starting deployment..."

# === 1. Prepare SSH key ===
SSH_KEY_PATH="$HOME/.ssh/deploy_key"
mkdir -p "$HOME/.ssh"
chmod 700 "$HOME/.ssh"

# Write the private key from the secret
echo "$DEPLOY_SSH_KEY" > "$SSH_KEY_PATH"
chmod 600 "$SSH_KEY_PATH"

# Optional: Add known_hosts (recommended)
if [[ -n "${DEPLOY_KNOWN_HOSTS:-}" ]]; then
  echo "$DEPLOY_KNOWN_HOSTS" > "$HOME/.ssh/known_hosts"
  chmod 600 "$HOME/.ssh/known_hosts"
else
  # Automatically add the host key (less secure but convenient)
  ssh-keyscan -H "$DEPLOY_HOST" >> "$HOME/.ssh/known_hosts" 2>/dev/null || true
fi

# === 2. Common SSH options ===
SSH_OPTS="-i $SSH_KEY_PATH -o StrictHostKeyChecking=yes -o UserKnownHostsFile=$HOME/.ssh/known_hosts"

echo "Connecting to $DEPLOY_USER@$DEPLOY_HOST ..."

# === 3. Example: Login to registry + deploy with Docker Compose ===
ssh $SSH_OPTS "$DEPLOY_USER@$DEPLOY_HOST" << EOF
  set -e

  echo "Logging into container registry..."
  echo "$REGISTRY_TOKEN" | docker login ghcr.io -u "$REGISTRY_USER" --password-stdin

  echo "Pulling new image: $IMAGE_REF"
  docker pull "$IMAGE_REF"

  echo "Deploying stack: $STACK_NAME"
  cd "$DEPLOY_PATH" || mkdir -p "$DEPLOY_PATH" && cd "$DEPLOY_PATH"

  # Example docker compose deploy (adjust to your setup)
  export IMAGE_REF="$IMAGE_REF"
  export APP_PORT="$APP_PORT"

  docker compose -f docker-compose.yml -p "$STACK_NAME" up -d --remove-orphans

  echo "Cleaning up old images..."
  docker image prune -f

  echo "Deployment completed successfully!"
EOF

# === 4. Clean up the private key (important for security) ===
rm -f "$SSH_KEY_PATH"

echo "Done."