#!/bin/bash
set -euo pipefail

dnf upgrade -y
dnf install -y httpd php php-fpm php-mysqli php-json mariadb105 amazon-efs-utils tar

mkdir -p /var/www/html/wordpress

if ! grep -Fq "${efs_id}:/ /var/www/html/wordpress efs " /etc/fstab; then
    printf '%s\n' "${efs_id}:/ /var/www/html/wordpress efs _netdev,tls,accesspoint=${access_point} 0 0" >>/etc/fstab
fi

if ! mountpoint -q /var/www/html/wordpress; then
    mount -t efs -o tls,accesspoint="${access_point}" "${efs_id}":/ /var/www/html/wordpress
fi

db_password="$(printf '%s' '${db_password_b64}' | base64 --decode)"

mysql --connect-timeout=10 \
    -h "${db_address}" -P "${db_port}" -u "${db_username}" \
    --password="$${db_password}" \
    -e "CREATE DATABASE IF NOT EXISTS wordpress;"

unset db_password

if [ ! -s /var/www/html/wordpress/wp-load.php ]; then
    curl -fsSL https://wordpress.org/latest.tar.gz |
        tar -xz --no-same-owner --strip-components=1 -C /var/www/html/wordpress
fi

if [ ! -s /var/www/html/wordpress/wp-config.php ]; then
    cat >/var/www/html/wordpress/wp-config.php <<EOF
<?php
define( 'DB_NAME', 'wordpress' );
define( 'DB_USER', '${db_username}' );
define( 'DB_PASSWORD', base64_decode('${db_password_b64}') );
define( 'DB_HOST', '${db_address}:${db_port}' );
define( 'DB_CHARSET', 'utf8mb4' );
define( 'DB_COLLATE', '' );
define( 'AUTH_KEY', '$(openssl rand -hex 32)' );
define( 'SECURE_AUTH_KEY', '$(openssl rand -hex 32)' );
define( 'LOGGED_IN_KEY', '$(openssl rand -hex 32)' );
define( 'NONCE_KEY', '$(openssl rand -hex 32)' );
define( 'AUTH_SALT', '$(openssl rand -hex 32)' );
define( 'SECURE_AUTH_SALT', '$(openssl rand -hex 32)' );
define( 'LOGGED_IN_SALT', '$(openssl rand -hex 32)' );
define( 'NONCE_SALT', '$(openssl rand -hex 32)' );
\$table_prefix = 'wp_';
if ( ! defined( 'ABSPATH' ) ) {
    define( 'ABSPATH', __DIR__ . '/' );
}
require_once ABSPATH . 'wp-settings.php';
EOF
fi

cat >/etc/httpd/conf.d/wordpress.conf <<'APACHE'
DocumentRoot "/var/www/html/wordpress"
<Directory "/var/www/html/wordpress">
    AllowOverride All
    Require all granted
</Directory>
APACHE

systemctl enable --now php-fpm
systemctl enable --now httpd