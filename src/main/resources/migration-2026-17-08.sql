-- Migration: criacao das tabelas base da API Jogador
-- Data: 2026-08-17
--
-- Tabelas correspondentes as entidades JPA:
--   - Jogador     -> jogadores
--   - Restaurante -> pedidos
--
-- Observacao: nenhuma das entidades utiliza @GeneratedValue, portanto o
-- id de cada registro deve ser informado manualmente pelo cliente da API
-- (nao ha auto incremento nem tabela de sequence).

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
