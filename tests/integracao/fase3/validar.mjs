import assert from 'node:assert/strict';
import { readdir, readFile } from 'node:fs/promises';
import { createRequire } from 'node:module';
import { resolve } from 'node:path';

const dependencias = process.argv[2];
assert(dependencias, 'Informe a pasta temporária que contém node_modules/@electric-sql/pglite.');
const require = createRequire(resolve(dependencias, 'package.json'));
const { PGlite } = require('@electric-sql/pglite');

const banco = new PGlite();
const migracoes = new URL('../../../supabase/migrations/', import.meta.url);
const consultas = new URL('../../../sql/consultas/', import.meta.url);
const carregarSql = (arquivo, pasta) => readFile(new URL(arquivo, pasta), 'utf8');
const executarConsulta = async (arquivo) => (await banco.query(await carregarSql(arquivo, consultas))).rows;
const primeiro = async (sql) => (await banco.query(sql)).rows[0];

try {
    const versao = await primeiro('show server_version_num');
    assert.match(versao.server_version_num, /^17\d{4}$/);
    await banco.exec('create role anon; create role authenticated; create role service_role');

    const arquivos = (await readdir(migracoes)).filter((arquivo) => /^\d{14}_.*\.sql$/.test(arquivo)).sort();
    assert(arquivos.length > 0, 'Nenhuma migração encontrada.');
    for (const arquivo of arquivos) {
        await banco.transaction(async (tx) => tx.exec(await carregarSql(arquivo, migracoes)));
        console.log(`Migração aplicada em memória: ${arquivo}`);
    }

    assert.deepEqual(await primeiro(`
        select
            (select count(*) from information_schema.tables
             where table_schema = 'transacional' and table_type = 'BASE TABLE')::int as transacionais,
            (select count(*) from information_schema.tables
             where table_schema = 'analitico' and table_type = 'BASE TABLE')::int as analiticas,
            (select count(*) from analitico.dim_calendario)::int as dias,
            (select count(*) from analitico.dim_calendario
             where data between date '2024-01-01' and date '2025-06-30')::int as dias_publicados,
            (select count(*) from analitico.dim_meses)::int as meses
    `), { transacionais: 10, analiticas: 11, dias: 731, dias_publicados: 547, meses: 18 });
    assert.deepEqual(await primeiro(`
        select mes_referencia::text, dia_semana_iso
        from analitico.dim_calendario where data = date '2024-02-29'
    `), { mes_referencia: '2024-02-01', dia_semana_iso: 4 });
    const semIndice = await banco.query(`
        select c.conname
        from pg_constraint as c
        join pg_namespace as n on n.oid = c.connamespace
        where n.nspname in ('transacional', 'analitico') and c.contype = 'f'
            and not exists (
                select from pg_index as i
                where i.indrelid = c.conrelid and i.indpred is null and i.indisvalid
                    and c.conkey = array(
                        select col from unnest(i.indkey::smallint[]) with ordinality as idx(col, pos)
                        where pos <= cardinality(c.conkey) order by pos
                    )
            )
    `);
    assert.deepEqual(semIndice.rows, []);
    console.log('Esquemas, calendário e índices de chaves estrangeiras conferidos.');

    await banco.exec(await carregarSql('amostra.sql', import.meta.url));
    assert.deepEqual(await primeiro(`
        select
            (select count(*)::int from transacional.itens_pedido) as itens_origem,
            (select count(*)::int from analitico.fato_vendas) as itens_analiticos,
            (select count(*)::int from analitico.vw_faturamento_mes_regiao where valor_meta is not null) as metas
    `), { itens_origem: 8, itens_analiticos: 8, metas: 90 });
    assert.deepEqual(await primeiro(`
        select valor_bruto::text, valor_faturamento::text from analitico.fato_vendas where id_pedido = 102
    `), { valor_bruto: '400.00', valor_faturamento: '0.00' });
    const esperarErro = (sql, code) => assert.rejects(banco.query(sql), { code });
    await esperarErro("insert into transacional.itens_pedido values (900, 1, 1, 1, 10, 0)", '23503');
    await esperarErro("insert into transacional.itens_pedido values (101, 1, 1, 1, 10, 0)", '23505');
    await esperarErro("insert into transacional.itens_pedido values (101, 3, 1, 0, 10, 0)", '23514');
    await esperarErro("insert into transacional.itens_pedido values (101, 3, 1, 1, 10, 20)", '23514');
    await esperarErro("insert into transacional.metas_faturamento values ('2025-01-02', 1, 10)", '23514');
    await esperarErro("insert into analitico.fato_metas values ('2025-01-01', 1, 10)", '23505');
    await esperarErro("update analitico.fato_metas set valor_meta = 'NaN' where id_regiao = 1", '23514');
    await esperarErro("update analitico.fato_vendas set mes_referencia = '2025-02-01' where id_pedido = 101", '23503');
    await esperarErro('update analitico.fato_vendas set id_regiao = 2 where id_pedido = 101', '23503');
    await esperarErro('update analitico.fato_vendas set valor_faturamento = 12 where id_pedido = 101', '428C9');
    console.log('Reconciliação da amostra, cancelamento e dez restrições conferidos.');

    let mensal = await executarConsulta('01_desempenho_mensal.sql');
    assert.equal(mensal.length, 18);
    assert.equal(mensal[0].faturamento_mes_anterior, null);
    assert.equal(mensal[0].faturamento_ano_anterior, null);
    assert.equal(mensal[1].variacao_mensal_pct, '-100.00');
    assert.equal(mensal[2].variacao_mensal_pct, null);
    assert.equal(mensal[12].faturamento, '350.00');
    assert.equal(mensal[12].valor_meta, '900.00');
    assert.equal(mensal[12].variacao_mensal_pct, '600.00');
    assert.equal(mensal[12].crescimento_anual_pct, '250.00');
    assert.equal(mensal[13].faturamento_acumulado_ano, '650.00');

    let regiao = await executarConsulta('02_faturamento_por_regiao.sql');
    assert.equal(regiao[0].regiao, 'Sudeste');
    assert.equal(regiao[0].participacao_pct, '76.92');
    assert.equal(regiao.find((linha) => linha.regiao === 'Norte').atingimento_pct, '0.00');
    assert.equal(regiao.at(-1).valor_meta, '3800.00');
    assert.equal(regiao.at(-1).atingimento_pct, '17.11');
    const ranking = await executarConsulta('03_ranking_produtos.sql');
    assert.deepEqual(ranking.map((linha) => linha.id_produto), [1, 2]);
    assert.equal(ranking[0].faturamento, '470.00');
    assert.equal(ranking[0].posicao_unidades, ranking[1].posicao_unidades);
    const [clientes] = await executarConsulta('04_pedidos_e_clientes.sql');
    assert.equal(Number(clientes.vendas), 4);
    assert.equal(Number(clientes.clientes_ativos), 2);
    assert.equal(Number(clientes.clientes_recorrentes), 1);
    assert.equal(clientes.ticket_medio, '162.50');

    await banco.exec("delete from analitico.fato_metas where mes_referencia = '2025-02-01' and id_regiao = 2");
    mensal = await executarConsulta('01_desempenho_mensal.sql');
    regiao = await executarConsulta('02_faturamento_por_regiao.sql');
    assert.equal(mensal[13].faturamento, '300.00');
    assert.equal(mensal[13].atingimento_pct, null);
    assert.equal(regiao.find((linha) => linha.regiao === 'Sul').valor_meta, null);
    assert.equal(regiao.at(-1).atingimento_pct, null);
    console.log('Quatro consultas conferidas, incluindo ausência de vendas, de metas e empates.');

    for (const perfil of ['anon', 'authenticated', 'service_role']) {
        await banco.exec(`set role ${perfil}`);
        await esperarErro('select * from analitico.vw_faturamento_mes_regiao', '42501');
        await esperarErro('select * from transacional.pedidos', '42501');
        await banco.exec('reset role');
    }
    await banco.exec('set role bi_vendas_leitura');
    await primeiro('select * from analitico.vw_faturamento_mes_regiao limit 1');
    await esperarErro("update analitico.dim_produtos set nome_produto = 'Outro'", '42501');
    await esperarErro('select * from transacional.pedidos', '42501');
    await banco.exec('reset role; set role bi_vendas_pipeline');
    await banco.exec("update analitico.dim_produtos set nome_produto = nome_produto where id_produto = 1");
    await banco.exec("update transacional.produtos set nome_produto = nome_produto where id_produto = 1");
    await esperarErro("insert into analitico.dim_meses (mes_referencia) values ('2025-07-01')", '42501');
    await esperarErro('delete from transacional.pedidos where id_pedido = 107', '42501');
    console.log('Perfis de carga, BI e Data API verificados.');
    console.log(`Validação concluída com PostgreSQL ${versao.server_version_num} em memória.`);
} finally {
    await banco.close();
}
