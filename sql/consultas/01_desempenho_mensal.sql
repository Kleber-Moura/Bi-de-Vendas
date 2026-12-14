-- Série nacional de todos os meses do cenário.
-- Calcule as janelas antes de restringir quais meses aparecem no relatório.
with totais_mensais as (
    select
        mes.mes_referencia,
        mes.ano,
        coalesce(sum(resumo.faturamento), 0) as faturamento,
        case
            when count(resumo.id_regiao) > 0
                and count(resumo.valor_meta) = count(resumo.id_regiao)
            then sum(resumo.valor_meta)
        end as valor_meta
    from analitico.dim_meses as mes
    left join analitico.vw_faturamento_mes_regiao as resumo using (mes_referencia)
    group by mes.mes_referencia, mes.ano
),
comparacoes as (
    select
        atual.*,
        lag(atual.faturamento) over (order by atual.mes_referencia) as faturamento_mes_anterior,
        anterior.faturamento as faturamento_ano_anterior,
        sum(atual.faturamento) over (
            partition by atual.ano
            order by atual.mes_referencia
            rows between unbounded preceding and current row
        ) as faturamento_acumulado_ano
    from totais_mensais as atual
    left join totais_mensais as anterior
        on anterior.mes_referencia = (atual.mes_referencia - interval '1 year')::date
)
select
    mes_referencia,
    faturamento,
    valor_meta,
    round(100 * faturamento / nullif(valor_meta, 0), 2) as atingimento_pct,
    faturamento_mes_anterior,
    round(100 * (faturamento - faturamento_mes_anterior)
        / nullif(faturamento_mes_anterior, 0), 2) as variacao_mensal_pct,
    faturamento_ano_anterior,
    round(100 * (faturamento - faturamento_ano_anterior)
        / nullif(faturamento_ano_anterior, 0), 2) as crescimento_anual_pct,
    faturamento_acumulado_ano
from comparacoes
order by mes_referencia;
