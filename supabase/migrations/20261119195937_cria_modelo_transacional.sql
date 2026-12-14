create schema transacional;
revoke all on schema transacional from public;

create table transacional.regioes (
    id_regiao smallint primary key check (id_regiao > 0),
    nome_regiao text not null unique check (
        nome_regiao in ('Norte', 'Nordeste', 'Centro-Oeste', 'Sudeste', 'Sul')
    )
);

create table transacional.localidades (
    id_localidade smallint primary key check (id_localidade > 0),
    sigla_uf text not null unique check (sigla_uf in (
        'AC', 'AL', 'AP', 'AM', 'BA', 'CE', 'DF', 'ES', 'GO', 'MA', 'MT', 'MS',
        'MG', 'PA', 'PB', 'PR', 'PE', 'PI', 'RJ', 'RN', 'RS', 'RO', 'RR', 'SC',
        'SP', 'SE', 'TO'
    )),
    nome_uf text not null check (btrim(nome_uf) <> ''),
    id_regiao smallint not null references transacional.regioes (id_regiao)
);

create table transacional.categorias (
    id_categoria integer primary key check (id_categoria > 0),
    nome_categoria text not null unique check (btrim(nome_categoria) <> '')
);

create table transacional.produtos (
    id_produto integer primary key check (id_produto > 0),
    nome_produto text not null check (btrim(nome_produto) <> ''),
    id_categoria integer not null references transacional.categorias (id_categoria)
);

create table transacional.clientes (
    id_cliente integer primary key check (id_cliente > 0),
    data_cadastro date not null check (isfinite(data_cadastro)),
    id_localidade smallint not null references transacional.localidades (id_localidade)
);

create table transacional.vendedores (
    id_vendedor integer primary key check (id_vendedor > 0),
    nome_vendedor text not null check (btrim(nome_vendedor) <> '')
);

create table transacional.canais (
    id_canal smallint primary key check (id_canal > 0),
    nome_canal text not null unique check (btrim(nome_canal) <> '')
);

create table transacional.pedidos (
    id_pedido bigint primary key check (id_pedido > 0),
    data_venda date not null check (isfinite(data_venda)),
    situacao_pedido text not null check (situacao_pedido in ('concluido', 'cancelado')),
    id_cliente integer not null references transacional.clientes (id_cliente),
    id_vendedor integer not null references transacional.vendedores (id_vendedor),
    id_canal smallint not null references transacional.canais (id_canal),
    id_localidade smallint not null references transacional.localidades (id_localidade)
);

create table transacional.itens_pedido (
    id_pedido bigint not null references transacional.pedidos (id_pedido),
    numero_item smallint not null check (numero_item > 0),
    id_produto integer not null references transacional.produtos (id_produto),
    quantidade smallint not null check (quantidade > 0),
    preco_unitario numeric(12,2) not null check (
        preco_unitario > 0 and preco_unitario <> 'NaN'::numeric
    ),
    valor_desconto numeric(18,2) not null check (
        valor_desconto between 0 and quantidade * preco_unitario
    ),
    primary key (id_pedido, numero_item)
);

create table transacional.metas_faturamento (
    mes_referencia date not null check (isfinite(mes_referencia) and extract(day from mes_referencia) = 1),
    id_regiao smallint not null references transacional.regioes (id_regiao),
    valor_meta numeric(18,2) not null check (valor_meta > 0 and valor_meta <> 'NaN'::numeric),
    primary key (mes_referencia, id_regiao)
);

create index localidades_regiao_idx on transacional.localidades (id_regiao);
create index produtos_categoria_idx on transacional.produtos (id_categoria);
create index clientes_localidade_idx on transacional.clientes (id_localidade);
create index pedidos_cliente_idx on transacional.pedidos (id_cliente);
create index pedidos_vendedor_idx on transacional.pedidos (id_vendedor);
create index pedidos_canal_idx on transacional.pedidos (id_canal);
create index pedidos_localidade_idx on transacional.pedidos (id_localidade);
create index itens_pedido_produto_idx on transacional.itens_pedido (id_produto);
create index metas_faturamento_regiao_idx on transacional.metas_faturamento (id_regiao);
