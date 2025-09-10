#!/bin/bash
set -e

echo "🚀 Starting Laravel container setup..."

# Step 1: Create Laravel project if not already present
if [ ! -f /var/www/html/composer.json ]; then
  echo "📦 Creating Laravel project (fila-starter)..."
  composer create-project --prefer-dist raugadh/fila-starter . --no-interaction
else
  echo "✅ Laravel project already exists. Skipping create-project."
fi

# Step 2: Ensure .env exists (don't overwrite existing)
if [ ! -f /var/www/html/.env ]; then
  echo "📄 Creating .env file with environment variables..."
  cat <<EOF > /var/www/html/.env
APP_NAME="${PROJECT_NAME}"
APP_ENV=local
APP_KEY=
APP_DEBUG=true
APP_TIMEZONE=Asia/Jakarta
APP_URL="https://${PROJECT_NAME}.test"
ASSET_URL="https://${PROJECT_NAME}.test"

DB_CONNECTION=mysql
DB_HOST=db
DB_PORT=3306
DB_DATABASE=central
DB_USERNAME=root
DB_PASSWORD=p455w0rd

SESSION_DRIVER=database
SESSION_LIFETIME=120

CACHE_STORE=database
QUEUE_CONNECTION=database
FILESYSTEM_DISK=local

MAIL_MAILER=log
MAIL_FROM_ADDRESS="hello@example.com"
MAIL_FROM_NAME="${PROJECT_NAME}"

VITE_APP_NAME="${PROJECT_NAME}"
EOF
else
  echo "📄 .env file already exists. Skipping."
fi

# Step 3: Wait for DB connection
DB_HOST=$(grep DB_HOST /var/www/html/.env | cut -d '=' -f2)
DB_PORT=$(grep DB_PORT /var/www/html/.env | cut -d '=' -f2)
DB_HOST=${DB_HOST:-db}
DB_PORT=${DB_PORT:-3306}

echo "⏳ Waiting for database at $DB_HOST:$DB_PORT..."
RETRIES=30
until nc -z "$DB_HOST" "$DB_PORT"; do
  if [ "$RETRIES" -le 0 ]; then
    echo "❌ Timeout waiting for database. Exiting."
    exit 1
  fi
  echo "Waiting for DB..."
  sleep 2
  RETRIES=$((RETRIES - 1))
done
echo "✅ Database is ready!"

# Step 4: Install dependencies if not already installed
if [ ! -d /var/www/html/vendor ]; then
  echo "📦 Installing composer dependencies..."
  composer install --no-interaction --prefer-dist --optimize-autoloader
fi

# Step 5: Generate app key if not already present
if ! grep -q "APP_KEY=base64" /var/www/html/.env; then
  echo "🔐 Generating Laravel app key..."
  php artisan key:generate --force
fi

# Step 6: Fix permissions
echo "🔧 Fixing permissions..."
mkdir -p /var/www/html/storage /var/www/html/bootstrap/cache
chown -R www-data:www-data /var/www/html/storage /var/www/html/bootstrap/cache
find /var/www/html/storage -type d -exec chmod 775 {} \;
find /var/www/html/storage -type f -exec chmod 664 {} \;

# Step 7: Run database migrations
echo "🗃️ Running migrations..."
if [ -z "$(ls database/migrations/*create_sessions_table.php 2>/dev/null)" ]; then
  php artisan session:table
fi
php artisan migrate --force
php artisan tenants:migrate || true

# Step 8: Create storage symbolic link
if [ ! -L /var/www/html/public/storage ]; then
  echo "🔗 Creating storage link..."
  php artisan storage:link || true
fi

# Step 9: Start cron
echo "🕒 Starting cron service..."
service cron start

# Step 10: Export development variables
ENV_FILE="/var/www/html/.env"
for VAR in XDEBUG PHP_IDE_CONFIG REMOTE_HOST; do
  if [ -z "${!VAR}" ] && [ -f "$ENV_FILE" ]; then
    VALUE=$(grep ^$VAR= "$ENV_FILE" | cut -d '=' -f 2-)
    if [ -n "$VALUE" ]; then
      sed -i "/$VAR/d" ~/.bashrc
      echo "export $VAR=$VALUE" >> ~/.bashrc
    fi
  fi
done
. ~/.bashrc

# Step 11: Set REMOTE_HOST default if still not defined
if [ -z "$REMOTE_HOST" ]; then
  REMOTE_HOST="host.docker.internal"
  sed -i "/REMOTE_HOST/d" ~/.bashrc
  echo "export REMOTE_HOST=\"$REMOTE_HOST\"" >> ~/.bashrc
  . ~/.bashrc
fi

# Step 12: Toggle Xdebug support (v3 syntax)
XDEBUG_CONFIG="/usr/local/etc/php/conf.d/docker-php-ext-xdebug.ini"

if [ "$XDEBUG" == "true" ] && [ ! -f "$XDEBUG_CONFIG" ]; then
  echo "🐞 Enabling Xdebug..."
  docker-php-ext-enable xdebug
  {
    echo "xdebug.mode=debug"
    echo "xdebug.start_with_request=yes"
    echo "xdebug.client_host=$REMOTE_HOST"
    echo "xdebug.client_port=9003"
  } > "$XDEBUG_CONFIG"
elif [ -f "$XDEBUG_CONFIG" ]; then
  echo "🔧 Disabling Xdebug..."
  rm -f "$XDEBUG_CONFIG"
fi

echo "✅ Laravel container setup complete. Ready to serve!"

exec "$@"
