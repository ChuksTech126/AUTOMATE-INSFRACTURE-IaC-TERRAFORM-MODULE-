#!/bin/bash
set -euo pipefail

dnf upgrade -y
dnf install -y nginx

cat >/etc/nginx/conf.d/reverse-proxy.conf <<'NGINX'
server {
    listen 80 default_server;
    server_name _;

    location = /healthz {
        access_log off;
        default_type text/plain;
        return 200 'ok';
    }

    location /wordpress/ {
        proxy_pass http://${wordpress_upstream}/;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }

    location = /wordpress {
        return 301 /wordpress/;
    }

    location /tooling/ {
        proxy_pass http://${tooling_upstream}/;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }

    location = /tooling {
        return 301 /tooling/;
    }

    location / {
        proxy_pass http://${wordpress_upstream};
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}

server {
    listen 80;
    server_name tooling.chuksapp.online;

    location / {
        proxy_pass http://${tooling_upstream};
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $http_x_forwarded_proto;
    }
}
NGINX

nginx -t
systemctl enable nginx
systemctl restart nginx