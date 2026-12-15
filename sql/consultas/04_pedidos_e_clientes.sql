-- Use NULL em id_regiao para todas as regiões.
with parametros as (
    select date '2025-01-01' as inicio, date '2025-07-01' as fim, null::smallint as id_regiao
),
pedidos as (
    select
        venda.id_pedido,
        venda.id_cliente,
        sum(venda.valor_faturamento) as faturamento
    from analitico.fato_vendas as venda
    cross join parametros as p
    where venda.mes_referencia >= p.inicio and venda.mes_referencia < p.fim
        and venda.situacao_pedido = 'concluido'
        and (p.id_regiao is null or venda.id_regiao = p.id_regiao)
    group by venda.id_pedido, venda.id_cliente
),
clientes as (
    select id_cliente, count(*) as pedidos, sum(faturamento) as faturamento
    from pedidos
    group by id_cliente
)
select
    coalesce(sum(faturamento), 0) as faturamento,
    coalesce(sum(pedidos), 0)::bigint as vendas,
    count(*) as clientes_ativos,
    count(*) filter (where pedidos >= 2) as clientes_recorrentes,
    round(sum(faturamento) / nullif(sum(pedidos), 0), 2) as ticket_medio
from clientes;
