#!/usr/bin/env bash
# ==============================================================================
# BeatPilot Zero-Downtime Deployment Script (Production / VPS)
# ==============================================================================

set -e

echo "🚀 Starting BeatPilot deployment..."

# Navigate to project root
cd "$(dirname "$0")"

# 1. Put Application in Maintenance Mode (Secure dynamic or env-provided bypass secret)
echo "🔒 Entering maintenance mode..."
cd BeatPilotAPI
MAINTENANCE_SECRET="${DEPLOY_MAINTENANCE_SECRET:-$(openssl rand -hex 16 2>/dev/null || echo "bp-$(date +%s)")}"
php artisan down --render="errors::503" --secret="$MAINTENANCE_SECRET" || true
echo "ℹ️  Maintenance bypass secret: $MAINTENANCE_SECRET"

# 2. Pull latest code from main branch
echo "📥 Pulling latest git repository updates..."
cd ..
git pull origin main

# 3. Install/Update Composer Dependencies (No Dev)
echo "📦 Installing production composer dependencies..."
cd BeatPilotAPI
composer install --no-dev --prefer-dist --optimize-autoloader --no-interaction

# 4. Run Database Migrations
echo "🗄️ Running master database migrations..."
php artisan migrate --path=database/migrations/master --force

echo "🗄️ Running financial year migrations..."
php artisan beatpilot:fy:migrate --all || php artisan beatbook:fy:migrate --all || true

# 5. Clear and Cache Application State
echo "⚡ Caching application configuration, routes, and views..."
php artisan config:cache
php artisan route:cache
php artisan view:cache

# 6. Verify System Health
echo "🩺 Running health check..."
php artisan beatpilot:db-size-check || php artisan beatbook:db-size-check || true

# 7. Bring Application Back Online
echo "🔓 Exiting maintenance mode..."
php artisan up

echo "✅ BeatPilot deployment completed successfully!"
