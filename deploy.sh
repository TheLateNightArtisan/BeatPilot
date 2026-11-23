#!/usr/bin/env bash
# ==============================================================================
# BeatBook Zero-Downtime Deployment Script (Hostinger / VPS)
# ==============================================================================

set -e

echo "🚀 Starting BeatBook deployment..."

# Navigate to project root
cd "$(dirname "$0")"

# 1. Put Application in Maintenance Mode
echo "🔒 Entering maintenance mode..."
cd backend
php artisan down --render="errors::503" --secret="beatbook-deploy-secret" || true

# 2. Pull latest code from main branch
echo "📥 Pulling latest git repository updates..."
cd ..
git pull origin main

# 3. Install/Update Composer Dependencies (No Dev)
echo "📦 Installing production composer dependencies..."
cd backend
composer install --no-dev --prefer-dist --optimize-autoloader --no-interaction

# 4. Run Database Migrations
echo "🗄️ Running master database migrations..."
php artisan migrate --path=database/migrations/master --force

echo "🗄️ Running financial year migrations..."
php artisan beatbook:fy:migrate --all || true

# 5. Clear and Cache Application State
echo "⚡ Caching application configuration, routes, and views..."
php artisan config:cache
php artisan route:cache
php artisan view:cache

# 6. Verify System Health
echo "🩺 Running health check..."
php artisan beatbook:db-size-check || true

# 7. Bring Application Back Online
echo "🔓 Exiting maintenance mode..."
php artisan up

echo "✅ BeatBook deployment completed successfully!"
