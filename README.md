# AWS EC2 Lab

Repositório com os artefatos da atividade de criação e configuração de uma instância EC2 na AWS.

## Objetivo

Provisionar uma instância Ubuntu na AWS, publicar uma página web simples com Nginx e registrar evidências de funcionamento e boas práticas adotadas.

## Conteúdo do repositório

- `RELATORIO.md`: relatório principal da atividade, com decisões técnicas, evidências e validação final.
- `user-data.sh`: script de provisionamento executado no primeiro boot da instância.
- `evidencias/`: saídas e capturas usadas para comprovar a configuração e o funcionamento da máquina.
- `.gitignore`: proteção para impedir versionamento de chave privada e identificadores locais temporários.

## O que foi configurado

- instância EC2 Ubuntu 24.04 LTS;
- acesso administrativo via SSH com chave ED25519;
- atualização inicial do sistema;
- instalação e habilitação do Nginx no boot;
- página HTML simples para validação do acesso externo;
- Security Group com liberação de SSH (22) e HTTP (80).

## Provisionamento automático

O arquivo `user-data.sh` automatiza a preparação da instância:

```bash
#!/bin/bash
set -e
exec > /var/log/user-data.log 2>&1

apt-get update -y
apt-get upgrade -y
apt-get install -y nginx
```

Depois disso, o script grava a página de teste em `/var/www/html/index.html` e habilita o serviço `nginx`.

## Como validar

Depois que a instância estiver em execução e com IP público:

```bash
ssh -i "sua-chave.pem" ubuntu@IP_PUBLICO
curl http://localhost
```

Validação externa:

```bash
curl http://IP_PUBLICO
```

O retorno esperado contém a mensagem `Maquina Virtual AWS funcionando!`.

## Segurança e versionamento

Este repositório nao deve armazenar:

- chaves privadas `.pem`;
- IDs temporarios locais de recursos AWS;
- credenciais da AWS.

Por isso, o `.gitignore` ignora arquivos como `*.pem`, `.instance_id`, `.sg_id` e `.ami_id`.

## Observacao

O arquivo `README_atividade.md` foi mantido fora do fluxo principal do repositório. O documento de referencia da entrega e `RELATORIO.md`.
