# Relatório de Evidências – Instância AWS EC2

## 1. Objetivo

O objetivo deste laboratório foi criar, configurar e disponibilizar uma máquina virtual utilizando o serviço Amazon Elastic Compute Cloud (Amazon EC2), da Amazon Web Services (AWS), aplicando práticas básicas de segurança, configuração de rede e administração de servidores.

Diferentemente de uma criação manual pelo Console AWS, todo o provisionamento deste laboratório foi realizado por meio da **AWS CLI**, o que também representa uma boa prática (infraestrutura reprodutível e auditável por linha de comando).

Ao final da atividade, a instância foi disponibilizada para acesso externo por meio de seu endereço IPv4 público, permitindo validar seu correto funcionamento através de uma página web.

## 2. Ambiente de execução

* **Conta:** AWS Academy Learner Lab (role `voclabs`, conta `512893589205`)
* **Ferramenta:** AWS CLI 1.46.0, instalada localmente sem privilégios de administrador (ambiente virtual Python em `D:\Tools\aws-cli-venv`)
* **Autenticação:** credenciais temporárias de sessão (Access Key, Secret Key, Session Token) obtidas no painel "AWS Details" do laboratório

## 3. Criação da máquina virtual

Foi criada uma instância no serviço Amazon EC2 com as seguintes configurações:

| Parâmetro | Valor |
|---|---|
| Nome da instância | `lab-ec2-web` |
| Instance ID | `i-02e0e6633fd8f3443` |
| Sistema operacional | Ubuntu Server 24.04.4 LTS (AMI `ami-052355af2a014bd2c`, oficial Canonical, owner `099720109477`) |
| Tipo da instância | `t3.micro` |
| Armazenamento | 8 GB, EBS `gp3`, `DeleteOnTermination=true` |
| Região / AZ | `us-east-1` / `us-east-1a` |
| Método de acesso administrativo | SSH com par de chaves ED25519 |
| Serviço disponibilizado | servidor web Nginx |
| Acesso externo | IPv4 público |
| Metadata service | IMDSv2 obrigatório (`HttpTokens=required`) |
| Data/hora de criação | 2026-08-26T01:05:28Z |

A escolha de uma instância `t3.micro` é adequada ao objetivo do laboratório, pois os recursos necessários para executar um servidor web simples são reduzidos — evitando o provisionamento excessivo de recursos computacionais (right-sizing).

O uso de IMDSv2 obrigatório é uma boa prática de segurança que evita ataques de SSRF contra o serviço de metadados da instância.

**Comando de criação utilizado:**
```bash
aws ec2 run-instances \
  --image-id ami-052355af2a014bd2c \
  --instance-type t3.micro \
  --key-name lab-ec2-web-ed25519-key \
  --security-group-ids sg-0620a3d9a37b2e0bb \
  --subnet-id subnet-09b703ebd03c49a2e \
  --associate-public-ip-address \
  --block-device-mappings '[{"DeviceName":"/dev/sda1","Ebs":{"VolumeSize":8,"VolumeType":"gp3","DeleteOnTermination":true}}]' \
  --metadata-options "HttpTokens=required,HttpEndpoint=enabled" \
  --user-data file://user-data.sh \
  --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=lab-ec2-web},{Key=Project,Value=computacao-nuvem-II},{Key=Environment,Value=laboratorio},{Key=Owner,Value=gabriel}]'
```

**Evidência 1 – Instância criada e em execução:**
```
State: running
InstanceType: t3.micro
AZ: us-east-1a
PrivateIp: 172.31.93.116
PublicIp: 54.227.209.52
StatusChecks: ok / ok
```
> Complementar com captura de tela do Console EC2 (Instances → lab-ec2-web) mostrando estado `Running` e status checks aprovados.

---

## 4. Escolha do par de chaves SSH

Foi utilizado um par de chaves do tipo **ED25519**, criado via CLI:

```bash
aws ec2 create-key-pair --key-name lab-ec2-web-ed25519-key \
  --key-type ed25519 --key-format pem \
  --query "KeyMaterial" --output text > lab-ec2-web-ed25519-key.pem
```

A escolha foi feita por se tratar de um algoritmo moderno, seguro e eficiente para autenticação SSH. Em comparação ao RSA, o ED25519 oferece elevado nível de segurança com chaves menores e melhor desempenho nas operações criptográficas.

O acesso à instância é realizado com:
```bash
ssh -i "lab-ec2-web-ed25519-key.pem" ubuntu@54.227.209.52
```

### 4.1 Proteção da chave privada (boa prática crítica)

A chave gerada pela AWS CLI veio com finais de linha CRLF (processo nativo Windows), o que o cliente OpenSSH rejeita (`error in libcrypto: unsupported`). Foi necessário normalizar para LF puro antes do primeiro uso.

Em seguida, as permissões NTFS do arquivo foram restringidas com `icacls`, removendo a herança do diretório e qualquer acesso de grupos amplos (`Usuários`, `Todos`, `Usuários autenticados`), deixando apenas o usuário do laboratório com leitura e `SYSTEM`/`Administradores` com controle total:

```powershell
icacls "lab-ec2-web-ed25519-key.pem" /inheritance:r
icacls "lab-ec2-web-ed25519-key.pem" /grant:r "PC\gabri:(R)"
icacls "lab-ec2-web-ed25519-key.pem" /grant:r "SYSTEM:(F)"
icacls "lab-ec2-web-ed25519-key.pem" /grant:r "BUILTIN\Administradores:(F)"
```

Resultado final (`icacls`):
```
lab-ec2-web-ed25519-key.pem BUILTIN\Administradores:(F)
                             AUTORIDADE NT\SISTEMA:(F)
                             PC\gabri:(R)
```

Esse procedimento no Windows tem a mesma finalidade do `chmod 400 chave.pem` em sistemas Linux: garantir que a credencial privada não seja acessível por outras contas do computador. A chave privada não deve ser compartilhada nem armazenada em repositórios públicos (o arquivo `.pem` foi mantido fora do controle de versão).

---

## 5. Configurações de rede

### 5.1 VPC
Foi utilizada a **VPC padrão** da conta: `vpc-08f340084307d11ca` (`172.31.0.0/16`), adequada por se tratar de uma arquitetura simples de laboratório, sem necessidade de segmentação avançada.

### 5.2 Sub-rede e Zona de Disponibilidade
Foi utilizada a sub-rede pública `subnet-09b703ebd03c49a2e` (`172.31.80.0/20`), na zona de disponibilidade `us-east-1a`, com atribuição automática de IPv4 público habilitada (`MapPublicIpOnLaunch=true`), necessária para SSH, atualização de pacotes e disponibilização da página web.

### 5.3 IPv4 público
Endereço público atribuído: **`54.227.209.52`**
Endereço privado (interno à VPC): `172.31.93.116`

### 5.4 Firewall – Security Group

Foi criado um Security Group específico:

```bash
aws ec2 create-security-group --group-name lab-ec2-web-sg \
  --description "Security group para lab EC2 - SSH e HTTP" \
  --vpc-id vpc-08f340084307d11ca
# GroupId: sg-0620a3d9a37b2e0bb

aws ec2 authorize-security-group-ingress --group-id sg-0620a3d9a37b2e0bb --protocol tcp --port 22 --cidr 0.0.0.0/0
aws ec2 authorize-security-group-ingress --group-id sg-0620a3d9a37b2e0bb --protocol tcp --port 80 --cidr 0.0.0.0/0
```

| Regra | Protocolo | Porta | Origem | Justificativa |
|---|---|---|---|---|
| SSH | TCP | 22 | `0.0.0.0/0` | Administração remota; facilita o laboratório, mas não é ideal para produção |
| HTTP | TCP | 80 | `0.0.0.0/0` | Acesso público à página servida pelo Nginx |

Em ambiente de produção, a regra SSH deveria ser restrita ao IP do administrador (`Meu IP`, ex.: `200.xxx.xxx.xxx/32`).

**Arquitetura resultante:**
```
Internet → Internet Gateway → VPC (172.31.0.0/16) → Sub-rede pública (us-east-1a)
                                                              │
                                                        EC2 lab-ec2-web
                                                        Ubuntu 24.04 + Nginx
                                                              │
                                                   Security Group lab-ec2-web-sg
                                                    TCP 22 (SSH)   TCP 80 (HTTP)
```

---

## 6. Conexão com a máquina pelo terminal

Conexão realizada via SSH a partir do Windows (Git Bash), utilizando IPv4 público, usuário `ubuntu`, chave ED25519 e porta 22 liberada no Security Group:

```bash
ssh -i "lab-ec2-web-ed25519-key.pem" ubuntu@54.227.209.52
```

**Validação do acesso:**
```
$ whoami
ubuntu
$ hostname
ip-172-31-93-116
$ cat /etc/os-release
PRETTY_NAME="Ubuntu 24.04.4 LTS"
NAME="Ubuntu"
VERSION_ID="24.04"
```

---

## 7. Atualização do sistema operacional (boa prática pós-instalação)

```bash
sudo apt-get update -y
sudo apt-get upgrade -y
```

Resultado:
```
Hit:1 http://us-east-1.ec2.archive.ubuntu.com/ubuntu noble InRelease
Hit:2 http://us-east-1.ec2.archive.ubuntu.com/ubuntu noble-updates InRelease
Hit:3 http://us-east-1.ec2.archive.ubuntu.com/ubuntu noble-backports InRelease
Hit:4 http://security.ubuntu.com/ubuntu noble-security InRelease
The following packages have been kept back:
  linux-aws linux-headers-aws linux-image-aws
0 upgraded, 0 newly installed, 0 to remove and 3 not upgraded.
```

Os pacotes de kernel (`linux-aws*`) ficaram retidos propositalmente pelo APT por exigirem reinicialização — comportamento padrão e seguro para não interromper a instância durante o laboratório.

---

## 8. Instalação e configuração do servidor web (Nginx)

A instalação foi automatizada via **user-data** (script executado no primeiro boot da instância — boa prática de provisionamento reprodutível, tipo *Infrastructure as Code*):

```bash
#!/bin/bash
set -e
apt-get update -y
apt-get upgrade -y
apt-get install -y nginx
cat > /var/www/html/index.html << 'EOF'
<!DOCTYPE html>
<html lang="pt-BR">
<head><meta charset="UTF-8"><title>Laboratorio AWS EC2</title></head>
<body>
    <h1>Maquina Virtual AWS funcionando!</h1>
    <p>Laboratorio de criacao e configuracao de uma instancia Amazon EC2.</p>
</body>
</html>
EOF
systemctl enable nginx
systemctl restart nginx
```

**Validação do serviço** (`sudo systemctl status nginx`):
```
● nginx.service - A high performance web server and a reverse proxy server
     Loaded: loaded (/usr/lib/systemd/system/nginx.service; enabled; preset: enabled)
     Active: active (running) since Wed 2026-08-26 01:07:17 UTC
   Main PID: 9648 (nginx)
      Tasks: 3
     CGroup: /system.slice/nginx.service
             ├─9648 "nginx: master process /usr/sbin/nginx -g daemon on;"
             ├─9649 "nginx: worker process"
             └─9650 "nginx: worker process"
```

`enabled` confirma a inicialização automática do Nginx em caso de reboot da instância.

---

## 9. Validação local (dentro da instância)

```
$ curl -s http://localhost
<!DOCTYPE html>
<html lang="pt-BR">
...
<h1>Maquina Virtual AWS funcionando!</h1>
...

$ sudo ss -tulpn
tcp   LISTEN 0  4096   0.0.0.0:22   0.0.0.0:*  users:(("sshd",...))
tcp   LISTEN 0  511    0.0.0.0:80   0.0.0.0:*  users:(("nginx",...))
tcp   LISTEN 0  4096   [::]:22      [::]:*     users:(("sshd",...))
tcp   LISTEN 0  511    [::]:80      [::]:*     users:(("nginx",...))
```

Apenas as portas 22 (SSH) e 80 (HTTP) estão expostas — nenhum serviço desnecessário foi publicado, seguindo o princípio de exposição mínima.

---

## 10. Validação externa (prova de funcionamento)

Teste realizado a partir do computador local (fora da AWS), via `curl`:

```
$ curl -s -o out.html -w "HTTP_STATUS=%{http_code}\n" http://54.227.209.52
HTTP_STATUS=200
```

Conteúdo retornado (idêntico ao servido localmente na instância):
```html
<h1>Maquina Virtual AWS funcionando!</h1>
<p>Laboratorio de criacao e configuracao de uma instancia Amazon EC2.</p>
```

Isso comprova que:
* a instância está ativa e com status checks aprovados;
* a rede (VPC, sub-rede, Internet Gateway) está funcionando;
* o IPv4 público foi configurado corretamente;
* o Security Group está liberando a porta 80;
* o Nginx está ativo e servindo o conteúdo esperado;
* a página é acessível publicamente pela Internet.

---

## 11. Prova final de entrega

**Link externo de acesso:**
```
http://54.227.209.52
```

Ao acessar esse endereço em qualquer navegador, é exibida a mensagem:
```
Máquina Virtual AWS funcionando!
```

> **Atenção:** este é um Learner Lab da AWS Academy — a sessão e as credenciais expiram em algumas horas. Enquanto a sessão do laboratório estiver ativa e a instância não for encerrada, o link permanece acessível. Recomenda-se acessar o link e capturar uma imagem do navegador como evidência visual antes de finalizar/encerrar o laboratório.

---

## 12. Boas práticas aplicadas

* instância dimensionada para a carga real (right-sizing, `t3.micro`);
* sistema operacional LTS (Ubuntu 24.04);
* autenticação exclusivamente por chave SSH ED25519 (sem senha);
* IMDSv2 obrigatório no serviço de metadados;
* volume EBS `gp3` com exclusão automática ao encerrar a instância;
* proteção rigorosa das permissões do arquivo de chave privada (ACL NTFS restrita);
* Security Group dedicado, com regras documentadas e mínimas (apenas 22 e 80);
* exposição somente dos serviços necessários (validado via `ss -tulpn`);
* atualização do sistema operacional logo após o provisionamento;
* inicialização automática do Nginx (`systemctl enable`);
* provisionamento via script `user-data` (reprodutível, versionável);
* uso de nomes descritivos e tags (`Name`, `Project`, `Environment`, `Owner`) para os recursos;
* uso de credenciais temporárias de sessão em vez de chaves de longo prazo (padrão do Learner Lab).

---

## 13. Melhorias para ambiente de produção

* restringir a regra SSH de `0.0.0.0/0` para um IP/CIDR confiável;
* servir a aplicação via HTTPS com certificado TLS (ex.: Let's Encrypt) e domínio próprio;
* usar Elastic IP para manter o endereço fixo entre reinícios;
* habilitar monitoramento (CloudWatch) e alarmes;
* configurar backups/snapshots do volume EBS;
* aplicar IAM com privilégio mínimo (política customizada em vez de `AmazonEC2FullAccess`);
* separar sub-redes públicas/privadas e distribuir por múltiplas AZs em caso de alta disponibilidade;
* automatizar todo o provisionamento com Terraform/CloudFormation;
* revisar periodicamente Security Groups e permissões de arquivos de credenciais.

---

## 14. Estimativa de custos (FinOps)

| Recurso | Estimativa mensal (730h, On-Demand, `us-east-1`) |
|---|---:|
| EC2 `t3.micro` (~US$ 0,0104/h) | US$ 7,59 |
| EBS `gp3` 8 GB (~US$ 0,08/GB/mês) | US$ 0,64 |
| IPv4 público (~US$ 0,005/h) | US$ 3,65 |
| **Total aproximado** | **US$ 11,88/mês** |

Como o laboratório é temporário (poucas horas de uso), o custo real é uma fração pequena desse valor — e, tratando-se de um AWS Academy Learner Lab, o consumo é coberto pelos créditos do laboratório, não pela conta pessoal.

Boas práticas FinOps aplicadas: right-sizing (`t3.micro`, 8 GB), modelo On-Demand (sem compromisso de longo prazo), uso de tags para rastreabilidade de custo, e recomendação de encerrar a instância assim que as evidências forem coletadas, evitando recursos ociosos.

---

## 15. Encerramento dos recursos (recomendado após coletar as evidências)

```bash
aws ec2 terminate-instances --instance-ids i-02e0e6633fd8f3443
aws ec2 delete-security-group --group-id sg-0620a3d9a37b2e0bb   # após a instância ser terminada
aws ec2 delete-key-pair --key-name lab-ec2-web-ed25519-key
```

Parar (`stop`) a instância não elimina todos os custos associados (o volume EBS continua sendo cobrado); por isso, ao final da atividade, a instância foi **terminada**, e não apenas parada.

---

## 16. Conclusão

O laboratório permitiu realizar, integralmente via AWS CLI, o processo de criação, configuração e disponibilização de uma máquina virtual EC2. Foram tomadas decisões de rede (VPC padrão, sub-rede pública, IPv4 público), segurança (Security Group mínimo, chave ED25519, IMDSv2, permissões NTFS restritas) e administração (atualização do sistema, Nginx habilitado no boot).

O ponto mais relevante identificado durante o processo foi a necessidade de tratar corretamente o arquivo de chave privada gerado no Windows: tanto a codificação de fim de linha (CRLF vs. LF) quanto as permissões NTFS via `icacls` precisaram ser ajustadas antes que o OpenSSH aceitasse a chave — reforçando que a segurança do ambiente depende tanto da configuração na AWS quanto da proteção das credenciais na máquina local.

A validação final, feita tanto localmente (dentro da instância, via `curl http://localhost`) quanto externamente (do computador local, via `curl http://54.227.209.52`, com HTTP 200), comprovou o funcionamento correto de toda a cadeia: rede, firewall, sistema operacional e serviço web.
