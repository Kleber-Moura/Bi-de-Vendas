create schema analitico;
revoke all on schema analitico from public;

create table analitico.dim_regioes (
    id_regiao smallint primary key check (id_regiao > 0),
    nome_regiao text not null unique check (
        nome_regiao in ('Norte', 'Nordeste', 'Centro-Oeste', 'Sudeste', 'Sul')
    )
);

create table analitico.dim_localidades (
    id_localidade smallint primary key check (id_localidade > 0),
    sigla_uf text not null unique check (sigla_uf in (
        'AC', 'AL', 'AP', 'AM', 'BA', 'CE', 'DF', 'ES', 'GO', 'MA', 'MT', 'MS',
        'MG', 'PA', 'PB', 'PR', 'PE', 'PI', 'RJ', 'RN', 'RS', 'RO', 'RR', 'SC',
        'SP', 'SE', 'TO'
    )),
    nome_uf text not null check (btrim(nome_uf) <> ''),
    id_regiao smallint not null check (id_regiao > 0),
    unique (id_localidade, id_regiao)
);

create table analitico.dim_categorias (
    id_categoria integer primary key check (id_categoria > 0),
    nome_categoria text not null unique check (btrim(nome_categoria) <> '')
);

create table analitico.dim_produtos (
    id_produto integer primary key check (id_produto > 0),
    nome_produto text not null check (btrim(nome_produto) <> '')
);

create table analitico.dim_clientes (
    id_cliente integer primary key check (id_cliente > 0),
    data_cadastro date not null check (isfinite(data_cadastro))
);

create table analitico.dim_vendedores (
    id_vendedor integer primary key check (id_vendedor > 0),
    nome_vendedor text not null check (btrim(nome_vendedor) <> '')
);

create table analitico.dim_canais (
    id_canal smallint primary key check (id_canal > 0),
    nome_canal text not null unique check (btrim(nome_canal) <> '')
);

create table analitico.dim_calendario (
    data date primary key check (isfinite(data)),
    mes_referencia date generated always as (date_trunc('month', data::timestamp)::date) stored not null,
    dia_mes smallint generated always as (extract(day from data)::smallint) stored not null,
    dia_semana_iso smallint generated always as (extract(isodow from data)::smallint) stored not null,
    unique (data, mes_referencia)
);

create table analitico.dim_meses (
    mes_referencia date primary key check (isfinite(mes_referencia) and extract(day from mes_referencia) = 1),
    ano smallint generated always as (extract(year from mes_referencia)::smallint) stored not null,
    numero_mes smallint generated always as (extract(month from mes_referencia)::smallint) stored not null,
    trimestre smallint generated always as (extract(quarter from mes_referencia)::smallint) stored not null
);

create table analitico.fato_vendas (
    id_pedido bigint not null check (id_pedido > 0),
    numero_item smallint not null check (numero_item > 0),
    data_venda date not null references analitico.dim_calendario (data),
    mes_referencia date not null references analitico.dim_meses (mes_referencia),
    id_regiao smallint not null references analitico.dim_regioes (id_regiao),
    id_localidade smallint not null references analitico.dim_localidades (id_localidade),
    id_cliente integer not null references analitico.dim_clientes (id_cliente),
    id_vendedor integer not null references analitico.dim_vendedores (id_vendedor),
    id_canal smallint not null references analitico.dim_canais (id_canal),
    id_produto integer not null references analitico.dim_produtos (id_produto),
    id_categoria integer not null references analitico.dim_categorias (id_categoria),
    situacao_pedido text not null check (situacao_pedido in ('concluido', 'cancelado')),
    quantidade smallint not null check (quantidade > 0),
    preco_unitario numeric(12,2) not null check (
        preco_unitario > 0 and preco_unitario <> 'NaN'::numeric
    ),
    valor_bruto numeric(18,2) generated always as (quantidade * preco_unitario) stored not null,
    valor_desconto numeric(18,2) not null check (
        valor_desconto between 0 and quantidade * preco_unitario
    ),
    valor_faturamento numeric(18,2) generated always as (
        case when situacao_pedido = 'concluido' then quantidade * preco_unitario - valor_desconto else 0 end
    ) stored not null,
    primary key (id_pedido, numero_item),
    foreign key (data_venda, mes_referencia) references analitico.dim_calendario (data, mes_referencia),
    foreign key (id_localidade, id_regiao) references analitico.dim_localidades (id_localidade, id_regiao)
);

create table analitico.fato_metas (
    mes_referencia date not null references analitico.dim_meses (mes_referencia),
    id_regiao smallint not null references analitico.dim_regioes (id_regiao),
    valor_meta numeric(18,2) not null check (valor_meta > 0 and valor_meta <> 'NaN'::numeric),
    primary key (mes_referencia, id_regiao)
);

create index fato_vendas_data_mes_idx on analitico.fato_vendas (data_venda, mes_referencia);
create index fato_vendas_mes_regiao_idx on analitico.fato_vendas (mes_referencia, id_regiao);
create index fato_vendas_regiao_idx on analitico.fato_vendas (id_regiao);
create index fato_vendas_localidade_regiao_idx on analitico.fato_vendas (id_localidade, id_regiao);
create index fato_vendas_cliente_idx on analitico.fato_vendas (id_cliente);
create index fato_vendas_vendedor_idx on analitico.fato_vendas (id_vendedor);
create index fato_vendas_canal_idx on analitico.fato_vendas (id_canal);
create index fato_vendas_produto_idx on analitico.fato_vendas (id_produto);
create index fato_vendas_categoria_idx on analitico.fato_vendas (id_categoria);
create index fato_metas_regiao_idx on analitico.fato_metas (id_regiao);
