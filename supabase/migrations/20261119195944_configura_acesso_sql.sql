-- Grupos sem login. A associação dos usuários acontece na configuração da carga e do Power BI.
do $$
begin
    if not exists (select from pg_roles where rolname = 'bi_vendas_pipeline') then
        create role bi_vendas_pipeline nologin;
    end if;
    if not exists (select from pg_roles where rolname = 'bi_vendas_leitura') then
        create role bi_vendas_leitura nologin;
    end if;
end;
$$;

revoke all on all tables in schema transacional, analitico from public;

do $$
declare
    perfil_api text;
begin
    for perfil_api in
        select rolname from pg_roles where rolname in ('anon', 'authenticated', 'service_role')
    loop
        execute format('revoke all on schema transacional, analitico from %I', perfil_api);
        execute format('revoke all on all tables in schema transacional, analitico from %I', perfil_api);
    end loop;
end;
$$;

grant usage on schema transacional, analitico to bi_vendas_pipeline;
grant select, insert, update on all tables in schema transacional to bi_vendas_pipeline;
grant select, insert, update on
    analitico.dim_regioes, analitico.dim_localidades, analitico.dim_categorias,
    analitico.dim_produtos, analitico.dim_clientes, analitico.dim_vendedores, analitico.dim_canais,
    analitico.fato_vendas, analitico.fato_metas
to bi_vendas_pipeline;
grant select on analitico.dim_calendario, analitico.dim_meses, analitico.vw_faturamento_mes_regiao
to bi_vendas_pipeline;

grant usage on schema analitico to bi_vendas_leitura;
grant select on all tables in schema analitico to bi_vendas_leitura;
