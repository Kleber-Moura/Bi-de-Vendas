# SQL e migrações

As migrações em [`supabase/migrations/`](../supabase/migrations/) foram geradas com a CLI do Supabase e são aplicadas em ordem de versão.

| Migração | Conteúdo |
| --- | --- |
| [`20261119195937`](../supabase/migrations/20261119195937_cria_modelo_transacional.sql) | Cria o esquema transacional, com 10 tabelas, restrições e índices para as chaves estrangeiras. |
| [`20261119195939`](../supabase/migrations/20261119195939_cria_modelo_analitico.sql) | Cria nove dimensões e dois fatos. As referências compostas protegem a correspondência da data com o mês e da UF com a região. |
| [`20261119195941`](../supabase/migrations/20261119195941_adiciona_calendario_e_consulta_mensal.sql) | Insere 731 dias e 18 meses e cria a visão mensal por região. Os demais catálogos e os fatos entram na fase 4. |
| [`20261119195944`](../supabase/migrations/20261119195944_configura_acesso_sql.sql) | Cria grupos sem login, separa permissões de carga e leitura e revoga acessos diretos dos perfis da Data API quando presentes. |

O PostgreSQL calcula o bruto e o faturamento como colunas geradas. O cancelamento preserva o bruto e zera o faturamento do item. As checagens que comparam tabelas ou a cobertura de um lote ficam na validação da carga, incluindo data de cadastro anterior ou igual à venda, pelo menos um item por pedido, correspondência da categoria e dos atributos da origem e presença das 90 metas esperadas.

## Consultas analíticas

Os resultados abaixo são da [amostra de integração](../tests/integracao/fase3/amostra.sql). As colunas com sufixo `_pct` usam escala percentual de 0 a 100 para participações, e podem superar 100 em indicadores como crescimento e atingimento.

| Consulta | Finalidade | Exemplo verificado |
| --- | --- | --- |
| [01. Desempenho mensal](../sql/consultas/01_desempenho_mensal.sql) | Série nacional com meta, atingimento, comparação com mês e ano anteriores e acumulado no ano. | Janeiro de 2025 com R$ 350 de faturamento, R$ 900 de meta e crescimento anual de 250%. |
| [02. Faturamento por região](../sql/consultas/02_faturamento_por_regiao.sql) | Receita, participação e atingimento por região e para o total. | No semestre inicial de 2025, Sudeste com 76,92% da receita e total de R$ 650 sobre R$ 3.800 de meta. |
| [03. Ranking de produtos](../sql/consultas/03_ranking_produtos.sql) | Ranking por faturamento e unidades, mantendo posições iguais para empates. | Produto A lidera o faturamento com R$ 470 e empata em unidades com o Produto B. |
| [04. Pedidos e clientes](../sql/consultas/04_pedidos_e_clientes.sql) | Pedidos distintos, ticket médio, clientes ativos e clientes recorrentes. | Quatro pedidos concluídos, dois clientes ativos, um recorrente e ticket médio de R$ 162,50. |

A visão `analitico.vw_faturamento_mes_regiao` agrega os itens antes de juntar as metas e mantém a grade dos meses com as regiões carregadas. Assim, cada par aparece uma vez. Um par sem vendas apresenta faturamento zero. Uma meta ausente permanece `NULL`; as consultas agregadas também devolvem `NULL` para meta e atingimento quando faltar qualquer meta no recorte. As datas em `parametros` delimitam meses completos, com início inclusivo e fim exclusivo.

## Validação local

O teste usa Node.js e PGlite 0.3.16, com PostgreSQL 17 em memória. A instalação ocorre fora do repositório. A execução parte de um banco vazio, aplica as migrações em ordem, carrega uma amostra temporária, executa as quatro consultas e verifica restrições e permissões.

```powershell
$pastaValidacao = Join-Path ([System.IO.Path]::GetTempPath()) 'bi-vendas-validacao-fase3'
npm.cmd install --prefix $pastaValidacao --no-audit --no-fund --save-exact '@electric-sql/pglite@0.3.16'
node tests/integracao/fase3/validar.mjs $pastaValidacao
```

Para reproduzir o esquema em uma instância PostgreSQL 17 separada, identifique explicitamente um banco de teste vazio e use um administrador desse ambiente com permissão para criar esquemas e grupos de acesso. O trecho abaixo usa `PGSERVICE` configurado localmente para o serviço `bi_vendas_teste`.

```powershell
$env:PGSERVICE = 'bi_vendas_teste'
$migracoes = Get-ChildItem 'supabase/migrations' -Filter '*.sql' | Sort-Object Name
foreach ($migracao in $migracoes) {
    psql -X --single-transaction --set=ON_ERROR_STOP=1 --file=$($migracao.FullName)
    if ($LASTEXITCODE -ne 0) { throw "Erro em $($migracao.Name)" }
}
```

O teste cobre o SQL e os privilégios PostgreSQL. A aplicação pelo histórico de migrações do Supabase hospedado e a configuração dos logins e da conexão do Power BI ficam pendentes de suas respectivas etapas.
