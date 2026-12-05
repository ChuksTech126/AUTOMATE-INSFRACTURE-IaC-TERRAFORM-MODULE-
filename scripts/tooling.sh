#!/bin/bash
set -euo pipefail

dnf upgrade -y
dnf install -y amazon-efs-utils git httpd mariadb105 php php-fpm php-json php-mysqli

app_dir="/var/www/html/tooling"
mkdir -p "$app_dir"

if ! grep -Fq "${efs_id}:/ $app_dir efs " /etc/fstab; then
    printf '%s\n' "${efs_id}:/ $app_dir efs _netdev,tls,accesspoint=${access_point} 0 0" >>/etc/fstab
fi

if ! mountpoint -q "$app_dir"; then
    mount -t efs -o tls,accesspoint="${access_point}" "${efs_id}":/ "$app_dir"
fi

if [ -d "$app_dir/.git" ]; then
    git -C "$app_dir" pull --ff-only
elif [ -z "$(find "$app_dir" -mindepth 1 -maxdepth 1 -print -quit)" ]; then
    git clone --depth 1 https://github.com/ChuksTech126/tooling.git "$app_dir"
else
    echo "Tooling EFS path is non-empty and is not a Git checkout" >&2
    exit 1
fi

php <<'PHP'
<?php
$path = '/var/www/html/tooling/html/functions.php';
$source = file_get_contents($path);
$old = "\$db = mysqli_connect('127.0.0.1', 'admin', 'admin', 'tooling');";
$new = "\$db = mysqli_connect(getenv('TOOLING_DB_HOST'), getenv('TOOLING_DB_USER'), base64_decode(getenv('TOOLING_DB_PASSWORD_B64')), 'tooling');";

if ($source === false) {
    fwrite(STDERR, "Unable to read tooling database configuration\n");
    exit(1);
}

if (strpos($source, $new) === false) {
    if (strpos($source, $old) === false) {
        fwrite(STDERR, "Unexpected tooling database configuration; refusing to deploy defaults\n");
        exit(1);
    }

    $source = str_replace($old, $new, $source);
    if (file_put_contents($path, $source) === false) {
        fwrite(STDERR, "Unable to configure the tooling database connection\n");
        exit(1);
    }
}
?>
PHP

db_password="$(printf '%s' '${db_password_b64}' | base64 --decode)"
MYSQL_PWD="$db_password" mysql --connect-timeout=10 \
    -h "${db_address}" -P "${db_port}" -u "${db_username}" <<'SQL'
CREATE DATABASE IF NOT EXISTS tooling CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE tooling;
CREATE TABLE IF NOT EXISTS users (
    id INT NOT NULL AUTO_INCREMENT,
    username VARCHAR(255) NOT NULL,
    password VARCHAR(255) NOT NULL,
    email VARCHAR(255) NOT NULL,
    user_type VARCHAR(255) NOT NULL,
    status VARCHAR(10) NOT NULL DEFAULT '0',
    PRIMARY KEY (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
SQL
unset db_password

cat >/etc/httpd/conf.d/tooling.conf <<EOF
DocumentRoot "/var/www/html/tooling/html"
DirectoryIndex index.php index.html
<Directory "/var/www/html/tooling/html">
    AllowOverride All
    Require all granted
</Directory>
SetEnv TOOLING_DB_HOST "${db_address}"
SetEnv TOOLING_DB_USER "${db_username}"
SetEnv TOOLING_DB_PASSWORD_B64 "${db_password_b64}"
EOF

php -l "$app_dir/html/functions.php"
httpd -t
systemctl enable --now php-fpm
systemctl enable --now httpd
systemctl restart httpd
