-- O calendário diário cobre anos completos. Os meses analíticos terminam em junho de 2025.
insert into analitico.dim_calendario (data)
select date '2024-01-01' + dias
from generate_series(0, date '2025-12-31' - date '2024-01-01') as serie(dias);

insert into analitico.dim_meses (mes_referencia)
select mes::date
from generate_series(timestamp '2024-01-01', timestamp '2025-06-01', interval '1 month') as serie(mes);

-- Uma linha por mês e região, inclusive quando a região não teve vendas.
create view analitico.vw_faturamento_mes_regiao with (security_invoker = true) as
with vendas as (
    select mes_referencia, id_regiao, sum(valor_faturamento) as faturamento
    from analitico.fato_vendas
    group by mes_referencia, id_regiao
)
select
    mes.mes_referencia,
    regiao.id_regiao,
    coalesce(vendas.faturamento, 0) as faturamento,
    metas.valor_meta
from analitico.dim_meses as mes
cross join analitico.dim_regioes as regiao
left join vendas using (mes_referencia, id_regiao)
left join analitico.fato_metas as metas using (mes_referencia, id_regiao);
