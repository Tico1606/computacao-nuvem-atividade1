#!/bin/bash
set -e
exec > /var/log/user-data.log 2>&1

apt-get update -y
apt-get upgrade -y
apt-get install -y nginx

cat > /var/www/html/index.html << 'EOF'
<!DOCTYPE html>
<html lang="pt-BR">
<head>
    <meta charset="UTF-8">
    <title>Laboratorio AWS EC2</title>
</head>
<body>
    <h1>Maquina Virtual AWS funcionando!</h1>
    <p>Laboratorio de criacao e configuracao de uma instancia Amazon EC2.</p>
</body>
</html>
EOF

systemctl enable nginx
systemctl restart nginx
