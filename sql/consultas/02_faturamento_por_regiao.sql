-- Ajuste o intervalo de meses com início inclusivo e fim exclusivo.
with parametros as (
    select date '2025-01-01' as inicio, date '2025-07-01' as fim
),
totais as (
    select
        resumo.id_regiao,
        grouping(resumo.id_regiao) = 1 as total_geral,
        sum(resumo.faturamento) as faturamento,
        case when count(resumo.valor_meta) = count(*) then sum(resumo.valor_meta) end as valor_meta
    from analitico.vw_faturamento_mes_regiao as resumo
    cross join parametros as p
    where resumo.mes_referencia >= p.inicio and resumo.mes_referencia < p.fim
    group by grouping sets ((resumo.id_regiao), ())
    having count(*) > 0
)
select
    coalesce(regiao.nome_regiao, 'Total geral') as regiao,
    totais.faturamento,
    totais.valor_meta,
    round(100 * totais.faturamento / nullif(geral.faturamento, 0), 2) as participacao_pct,
    round(100 * totais.faturamento / nullif(totais.valor_meta, 0), 2) as atingimento_pct
from totais
left join analitico.dim_regioes as regiao using (id_regiao)
cross join (select faturamento from totais where total_geral) as geral
order by totais.total_geral, totais.faturamento desc, totais.id_regiao;
