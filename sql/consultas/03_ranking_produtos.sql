-- Exibe até dez posições por faturamento, incluindo empates na décima posição.
with parametros as (
    select date '2025-01-01' as inicio, date '2025-07-01' as fim
),
totais as (
    select
        venda.id_produto,
        sum(venda.quantidade) as unidades_vendidas,
        sum(venda.valor_faturamento) as faturamento
    from analitico.fato_vendas as venda
    cross join parametros as p
    where venda.mes_referencia >= p.inicio and venda.mes_referencia < p.fim
        and venda.situacao_pedido = 'concluido'
    group by venda.id_produto
),
ranking as (
    select
        totais.*,
        dense_rank() over (order by faturamento desc) as posicao_faturamento,
        dense_rank() over (order by unidades_vendidas desc) as posicao_unidades
    from totais
)
select
    produto.id_produto,
    produto.nome_produto,
    ranking.unidades_vendidas,
    ranking.faturamento,
    ranking.posicao_faturamento,
    ranking.posicao_unidades
from ranking
join analitico.dim_produtos as produto using (id_produto)
where ranking.posicao_faturamento <= 10
order by ranking.posicao_faturamento, produto.id_produto;
