# Jogador API

API REST para estudo, com persistência de dados via JPA/Hibernate, banco de
dados relacional (MySQL), documentação Swagger/OpenAPI, múltiplos profiles
de execução (`dev`/`prd`) e suporte a Docker. O projeto expõe o CRUD de duas
entidades: **Jogador** e **Restaurante** (pedidos de um restaurante).

---

## 🚀 Quick Start — executando a partir da imagem do Docker Hub

Esta seção contém tudo que é necessário para rodar a aplicação **usando
apenas o Docker instalado na máquina** — não é necessário clonar o
repositório, nem ter Java, Maven ou um cliente MySQL instalados. Todos os
comandos abaixo são autocontidos.

### 1. Baixar a imagem

```sh
docker pull biloschycki/cp4-microservice-api1:1.0
```

### 2. Subir um banco de dados MySQL em uma rede Docker

Para funcionar de forma confiável em qualquer sistema operacional (Linux,
Windows, macOS), crie uma rede Docker dedicada e suba o MySQL nela:

```sh
docker network create jogador-net

docker run -d \
  --name mysql-jogador \
  --network jogador-net \
  -e MYSQL_ROOT_PASSWORD=root_pwd \
  -e MYSQL_DATABASE=jogador_prd \
  -p 3306:3306 \
  mysql:8
```

Aguarde o MySQL ficar pronto para aceitar conexões antes de prosseguir
(a primeira inicialização do container pode levar alguns segundos):

```sh
until docker exec mysql-jogador mysqladmin ping -uroot -proot_pwd --silent; do
  echo "Aguardando o MySQL iniciar..."
  sleep 2
done
```

### 3. (Somente para o profile `prd`) Criar o schema com o script de migration

O profile `prd` **não cria tabelas automaticamente** (`ddl-auto=none`), então
é necessário criar as tabelas antes de subir a aplicação nesse profile. O
comando abaixo executa o script de migration **diretamente dentro do
container do MySQL** (usando o cliente `mysql` que já vem na própria
imagem `mysql:8`), então não é necessário instalar nada no host nem clonar
o repositório — o DDL completo (mesmo conteúdo de
`src/main/resources/migration-2026-17-08.sql`) já está embutido no comando:

```sh
docker exec -i mysql-jogador mysql -uroot -proot_pwd jogador_prd <<'EOF'
create table jogadores (
    id bigint not null,
    nome_jogador char(70) not null,
    time_jogador char(70) not null,
    numero_jogador int not null,
    posicao_jogador varchar(255) not null,
    primary key (id)
) engine = InnoDB;

create table pedidos (
    id bigint not null,
    nome_prato char(70) not null,
    numero_mesa int not null,
    quantidade_prato int not null,
    valor_pedido decimal(38, 2) not null,
    primary key (id)
) engine = InnoDB;
EOF
```

### 4. Executar a aplicação

O comando abaixo já contempla o mapeamento da porta 8080, a seleção do
profile e todas as variáveis de ambiente necessárias.

**Profile `prd`:**

```sh
docker run -d \
  --name jogador-api \
  --network jogador-net \
  -p 8080:8080 \
  -e SPRING_PROFILES_ACTIVE=prd \
  -e DB_SERVER_URL=mysql-jogador \
  -e DB_SERVER_PORT=3306 \
  -e DB_SCHEMA=jogador_prd \
  -e DB_USER=root \
  -e DB_PWD=root_pwd \
  biloschycki/cp4-microservice-api1:1.0
```

**Profile `dev`** (schema é criado automaticamente, não precisa do passo 3):

```sh
docker run -d \
  --name jogador-api \
  --network jogador-net \
  -p 8080:8080 \
  -e SPRING_PROFILES_ACTIVE=dev \
  -e DB_SERVER_URL=mysql-jogador \
  -e DB_SERVER_PORT=3306 \
  -e DB_USER=root \
  -e DB_PWD=root_pwd \
  biloschycki/cp4-microservice-api1:1.0
```

> **Alternativa (apenas Docker Desktop no Windows/macOS):** é possível usar
> `-e DB_SERVER_URL=host.docker.internal` para conectar a um MySQL rodando
> direto na máquina host, sem precisar criar uma rede Docker. Em Linux isso
> geralmente não funciona sem a flag adicional
> `--add-host=host.docker.internal:host-gateway` no `docker run`.

### 5. Verificar se a aplicação subiu corretamente

Os containers rodam em segundo plano (`-d`), então é possível checar os
logs e testar a API em seguida, sem travar o terminal:

```sh
docker logs jogador-api
```

Procure pela mensagem `Started JogadorApplication` na saída. Se preferir
acompanhar em tempo real (interativo, não recomendado em scripts
automatizados pois não retorna sozinho), use `docker logs -f jogador-api`
e interrompa com `Ctrl+C` quando a mensagem aparecer.

Depois, teste com:

```sh
curl -i http://localhost:8080/api/v1/jogadores
```

Uma resposta `200 OK` (com `[]` na primeira execução, já que o banco está
vazio) confirma que a aplicação subiu e está conectada ao banco.

### 6. Acessar a aplicação

- API: `http://localhost:8080`
- Swagger/OpenAPI (documentação interativa): `http://localhost:8080/`

---

## 🏗️ Arquitetura do Projeto


O projeto aplica **separação de responsabilidades** entre as camadas da
aplicação. As Controllers não recebem nem retornam entidades JPA
diretamente — toda a entrada e saída de dados da API é feita através de DTOs.

### Camadas

- **DTOs de Request** (`dto/request`): dados recebidos nas operações de
  criação (`POST`) e atualização (`PUT`), com validação via Bean Validation
  (`jakarta.validation`). `JogadorRequestDTO`, `RestauranteRequestDTO`.
- **DTOs de Response** (`dto/response`): dados retornados pela API em todas
  as operações (criação, consulta, atualização e listagem).
  `JogadorResponseDTO`, `RestauranteResponseDTO`.
- **Mappers** (`mapper`): centralizam a conversão entre Entities e DTOs
  (`toEntity`, `toResponseDTO`, `updateEntityFromDto`). `JogadorMapper`,
  `RestauranteMapper`.
- **Services** (`service`): regras de negócio do CRUD, orquestrando
  Repository e Mapper. `JogadorService`, `RestauranteService`.
- **Exceptions** (`exception`): `ResourceNotFoundException` +
  `GlobalExceptionHandler` (`@RestControllerAdvice`), centralizando o
  tratamento de erros (404 / 400 de validação).
- **Controllers** (`controller`): recebem/retornam apenas DTOs, delegando
  a lógica para o Service.
- **Model** (`model`) e **Repository** (`repository`): entidades JPA e
  acesso ao banco de dados.

### Fluxo de uma requisição

```
Controller (DTO)  →  Service  →  Mapper (DTO <-> Entity)  →  Repository (Entity)  →  Banco de Dados
```

### Estrutura de pacotes

```
com.github.biloschycki.jogador
├── controller         # Recebe/retorna DTOs, delega para o Service
├── dto
│   ├── request         # JogadorRequestDTO, RestauranteRequestDTO
│   └── response         # JogadorResponseDTO, RestauranteResponseDTO
├── mapper              # JogadorMapper, RestauranteMapper
├── service             # JogadorService, RestauranteService
├── model               # Entidades JPA (Jogador, Restaurante)
├── repository          # Interfaces JpaRepository
└── exception           # ResourceNotFoundException, GlobalExceptionHandler
```

> **Observação:** as entidades `Jogador` e `Restaurante` não possuem geração
> automática de identificador (sem `@GeneratedValue`). Por isso, o `id` é um
> campo opcional no DTO de request e, quando informado na criação, é
> utilizado como identificador do registro. Em atualizações (`PUT`), o `id`
> do *path variable* sempre prevalece sobre o valor enviado no corpo.

---

## 📋 Pré-requisitos

Para executar o projeto localmente, você precisará ter instalado:

- Java 17+
- Maven
- MySQL (ou Docker, para subir o banco em container)
- Docker (opcional, para build/execução via container)

---

## ⚙️ Profiles do Spring Boot

O projeto possui três arquivos de configuração:

| Arquivo                        | Uso                                                                |
|---------------------------------|---------------------------------------------------------------------|
| `application.properties`       | Configuração base/fallback, usada quando nenhum profile é ativado |
| `application-dev.properties`   | Profile de **desenvolvimento** (schema fixo `jogador_dev`)        |
| `application-prd.properties`   | Profile de **produção** (todas as variáveis são obrigatórias)     |

O profile ativo é definido pela variável de ambiente `SPRING_PROFILES_ACTIVE`.

- Em **dev**: `ddl-auto=update` e `show-sql=true` (Hibernate cria/atualiza o
  schema automaticamente, útil durante o desenvolvimento).
- Em **prd**: `ddl-auto=none` e `show-sql=false` — em produção o schema deve
  ser criado/versionado via script de migration
  (`src/main/resources/migration-2026-17-08.sql`), nunca por auto geração do
  Hibernate.

### Variáveis de ambiente

| Variável | Descrição | Exemplo |
|---|---|---|
| `DB_SERVER_URL` | Endereço do servidor do banco de dados | `localhost` |
| `DB_SERVER_PORT` | Porta do banco de dados | `3306` |
| `DB_SCHEMA` | Nome do schema (usado no profile base) | `jogador` |
| `DB_USER` | Usuário do banco de dados | `root` |
| `DB_PWD` | Senha do banco de dados | `root_pwd` |
| `SPRING_PROFILES_ACTIVE` | Profile ativo do Spring Boot | `dev` |

> Em `dev`, os valores acima possuem *fallback* padrão (não é obrigatório
> defini-los). Em `prd`, todas as variáveis são **obrigatórias**.

---

## 🚀 Execução local

### 1. Configurar as variáveis de ambiente (opcional em dev)

**Linux / macOS**

```sh
export DB_SERVER_URL=localhost
export DB_SERVER_PORT=3306
export DB_SCHEMA=jogador_dev
export DB_USER=root
export DB_PWD=root_pwd
export SPRING_PROFILES_ACTIVE=dev
```

**Windows PowerShell**

```powershell
$env:DB_SERVER_URL="localhost"
$env:DB_SERVER_PORT="3306"
$env:DB_SCHEMA="jogador_dev"
$env:DB_USER="root"
$env:DB_PWD="root_pwd"
$env:SPRING_PROFILES_ACTIVE="dev"
```

### 2. Subir o banco de dados

Com Docker:

```sh
docker run -d \
  --name mysql-container \
  -e MYSQL_ROOT_PASSWORD=root_pwd \
  -e MYSQL_DATABASE=jogador_dev \
  -p 3306:3306 \
  mysql:8
```

Verifique se o container está rodando:

```sh
docker ps
```

### 3. Executar a aplicação

Com Maven:

```sh
mvn spring-boot:run
```

Ou com o Maven Wrapper:

```sh
./mvnw spring-boot:run
```

No Windows:

```powershell
.\mvnw.cmd spring-boot:run
```

A aplicação será iniciada em:

```text
http://localhost:8080
```

---

## 🐳 Execução com Docker

### 1. Build da imagem

Na raiz do projeto (onde está o `Dockerfile`), execute:

```sh
docker build -t cp4-microservice-api1:1.0 .
```

### 2. Executar o container

Caso o banco de dados esteja rodando na máquina host, utilize
`host.docker.internal` para que o container consiga acessá-lo.

```sh
docker run \
  -p 8080:8080 \
  -e DB_SERVER_URL=host.docker.internal \
  -e DB_SERVER_PORT=3306 \
  -e DB_SCHEMA=jogador_dev \
  -e DB_USER=root \
  -e DB_PWD=root_pwd \
  -e SPRING_PROFILES_ACTIVE=dev \
  cp4-microservice-api1:1.0
```

Para simular produção:

```sh
docker run \
  -p 8080:8080 \
  -e DB_SERVER_URL=host.docker.internal \
  -e DB_SERVER_PORT=3306 \
  -e DB_SCHEMA=jogador_prd \
  -e DB_USER=root \
  -e DB_PWD=root_pwd \
  -e SPRING_PROFILES_ACTIVE=prd \
  cp4-microservice-api1:1.0
```

A aplicação ficará disponível em:

```text
http://localhost:8080
```

> **Nota:** `host.docker.internal` permite que o container acesse serviços
> executados na máquina host. Em Linux, dependendo da configuração do
> Docker, pode ser necessário utilizar `--add-host=host.docker.internal:host-gateway`
> ou uma configuração de rede diferente.

### Comandos úteis do Docker

```sh
docker ps                        # containers em execução
docker ps -a                     # todos os containers
docker stop <container_id>       # parar um container
docker rm <container_id>         # remover um container
docker images                    # listar imagens
docker rmi cp4-microservice-api1:1.0       # remover a imagem
```

---

## 📤 Publicando a imagem no Docker Hub

Usuário do Docker Hub deste projeto: **`biloschycki`**

### 1. Login

```sh
docker login
```

Informe seu username (`biloschycki`) e senha, ou de preferência um Access
Token (gerado em *Account Settings > Security* no Docker Hub).

### 2. Build da imagem com o nome do repositório

O nome da imagem **precisa** seguir o padrão `usuario/nome-da-imagem` para o
Docker Hub aceitar o `push`:

```sh
docker build -t biloschycki/cp4-microservice-api1:1.0 .
```

> Se você já tiver buildado a imagem localmente como `cp4-microservice-api1:1.0` (sem
> o prefixo do usuário), não precisa rebuildar — basta criar uma nova tag:
> `docker tag cp4-microservice-api1:1.0 biloschycki/cp4-microservice-api1:1.0`

### 3. Conferir a imagem local

```sh
docker images
```

Confirme que aparece uma linha com `REPOSITORY = biloschycki/cp4-microservice-api1` e
`TAG = 1.0`.

### 4. Enviar (push) a imagem

```sh
docker push biloschycki/cp4-microservice-api1:1.0
```

### 5. (Opcional) Marcar também como `latest`

```sh
docker tag biloschycki/cp4-microservice-api1:1.0 biloschycki/cp4-microservice-api1:latest
docker push biloschycki/cp4-microservice-api1:latest
```

### 6. Verificar no Docker Hub

Acesse [hub.docker.com/r/biloschycki/cp4-microservice-api1](https://hub.docker.com/r/biloschycki/cp4-microservice-api1)
e confirme que a(s) tag(s) aparecem listadas. O repositório é criado
automaticamente no primeiro `push` (por padrão fica público — pode ser
tornado privado nas configurações do repositório, se necessário).

### 7. Rodar a imagem publicada em qualquer máquina

Depois de publicada, qualquer pessoa com Docker instalado pode baixar e
rodar a API sem precisar do código-fonte:

```sh
docker pull biloschycki/cp4-microservice-api1:1.0
```

Veja a seção **[🚀 Quick Start](#-quick-start--executando-a-partir-da-imagem-do-docker-hub)**,
no topo deste README, para o comando `docker run` completo (mapeamento de
porta, seleção de profile e variáveis de ambiente).

---

## 🗄️ Script de Migration

O arquivo `src/main/resources/migration-2026-17-08.sql` contém o DDL de
criação das tabelas correspondentes às entidades JPA:

| Entidade      | Tabela      |
|---------------|-------------|
| `Jogador`     | `jogadores` |
| `Restaurante` | `pedidos`   |

Ele pode ser usado para provisionar o schema manualmente em ambientes onde
`ddl-auto` está desativado (por exemplo, no profile `prd`, onde
`ddl-auto=none`). Basta executá-lo diretamente no schema de destino,
utilizando o client de sua preferência (MySQL CLI, Workbench, DBeaver, etc.):

```sh
mysql -h <DB_SERVER_URL> -P <DB_SERVER_PORT> -u <DB_USER> -p <DB_SCHEMA> < src/main/resources/migration-2026-17-08.sql
```

> Como as entidades não utilizam `@GeneratedValue`, o `id` de cada registro
> deve ser sempre informado manualmente pelo cliente da API — não há
> auto incremento nem tabela de sequence.

---

## 📑 Documentação Swagger / OpenAPI

Com a aplicação rodando, a documentação interativa pode ser acessada em:

```text
http://localhost:8080/
```

(rota configurada via `springdoc.swagger-ui.path=/`)

Nela é possível visualizar e testar todas as rotas, incluindo os schemas
dos DTOs de request e response de cada entidade.

---

## 🧪 Testando a API

Você pode testar os endpoints utilizando:

* Swagger UI (`http://localhost:8080/`)
* Postman
* Insomnia
* Navegador (para requisições GET)

### Endpoints disponíveis

**Jogadores** — `api/v1/jogadores`

| Verbo  | Rota                     | Corpo (Request)       | Retorno (Response)          |
|--------|--------------------------|------------------------|-------------------------------|
| POST   | `/api/v1/jogadores`      | `JogadorRequestDTO`   | `JogadorResponseDTO`        |
| GET    | `/api/v1/jogadores`      | -                       | `List<JogadorResponseDTO>`  |
| GET    | `/api/v1/jogadores/{id}` | -                       | `JogadorResponseDTO`        |
| PUT    | `/api/v1/jogadores/{id}` | `JogadorRequestDTO`   | `JogadorResponseDTO`        |
| DELETE | `/api/v1/jogadores/{id}` | -                       | -                              |

**Pedidos (Restaurante)** — `api/v1/pedidos`

| Verbo  | Rota                    | Corpo (Request)           | Retorno (Response)             |
|--------|-------------------------|-----------------------------|------------------------------------|
| POST   | `/api/v1/pedidos`       | `RestauranteRequestDTO`   | `RestauranteResponseDTO`        |
| GET    | `/api/v1/pedidos`       | -                            | `List<RestauranteResponseDTO>`  |
| GET    | `/api/v1/pedidos/{id}`  | -                            | `RestauranteResponseDTO`        |
| PUT    | `/api/v1/pedidos/{id}`  | `RestauranteRequestDTO`   | `RestauranteResponseDTO`        |
| DELETE | `/api/v1/pedidos/{id}`  | -                            | -                                  |

Exemplo de corpo para `POST /api/v1/jogadores`:

```json
{
  "id": 1,
  "nome": "Nome do Jogador",
  "time": "Nome do Time",
  "numero": 10,
  "posicao": "Atacante"
}
```

Exemplo de corpo para `POST /api/v1/pedidos`:

```json
{
  "id": 1,
  "nome": "Feijoada",
  "numero": 5,
  "quantidade": 2,
  "valor": 89.90
}
```

---

## 🔐 Segurança

Não versione credenciais reais no repositório. Recomenda-se utilizar um
arquivo `.env` local para desenvolvimento (adicionado ao `.gitignore`), e um
`.env.example` versionável como referência:

```env
DB_SERVER_URL=localhost
DB_SERVER_PORT=3306
DB_SCHEMA=jogador_dev
DB_USER=root
DB_PWD=root_pwd
SPRING_PROFILES_ACTIVE=dev
```

---

## ⚠️ Possíveis Problemas

* **Erro de porta em uso:** altere `server.port` ou a porta exposta no Docker
* **Erro de conexão com banco:** verifique se o container do MySQL está
  rodando e se as variáveis de ambiente (`DB_SERVER_URL`, `DB_SERVER_PORT`,
  `DB_SCHEMA`, `DB_USER`, `DB_PWD`) estão corretas
* **Erro no Maven:** verifique se o Maven está instalado e configurado no PATH
* **Erro 400 (Bad Request) ao criar/atualizar:** verifique se todos os campos
  obrigatórios do DTO de request foram enviados corretamente (a resposta traz
  o detalhamento dos campos inválidos)
* **Profile `prd` não sobe:** confirme que todas as variáveis de ambiente
  obrigatórias (`DB_SERVER_URL`, `DB_SERVER_PORT`, `DB_SCHEMA`, `DB_USER`,
  `DB_PWD`) foram definidas, pois esse profile não possui valores padrão

---

## ✅ Pronto!

Agora sua aplicação deve estar rodando corretamente, com suporte a múltiplos
profiles, Docker e script de migration 🚀
