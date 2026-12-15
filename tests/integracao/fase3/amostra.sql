-- Amostra criada apenas no banco local em memória da validação.
insert into transacional.regioes values
    (1, 'Sudeste'), (2, 'Sul'), (3, 'Centro-Oeste'), (4, 'Nordeste'), (5, 'Norte');
insert into transacional.localidades values
    (1, 'SP', 'São Paulo', 1), (2, 'RS', 'Rio Grande do Sul', 2);
insert into transacional.categorias values (1, 'Eletrônicos'), (2, 'Casa');
insert into transacional.produtos values (1, 'Produto A', 1), (2, 'Produto B', 2), (3, 'Produto C', 2);
insert into transacional.clientes values (1, '2023-12-01', 1), (2, '2023-12-10', 2);
insert into transacional.vendedores values (1, 'Vendedor A');
insert into transacional.canais values (1, 'E-commerce');

insert into transacional.pedidos values
    (101, '2025-01-03', 'concluido', 1, 1, 1, 1),
    (102, '2025-01-03', 'cancelado', 1, 1, 1, 1),
    (103, '2025-01-04', 'concluido', 1, 1, 1, 1),
    (104, '2025-01-05', 'concluido', 2, 1, 1, 2),
    (105, '2025-02-07', 'concluido', 1, 1, 1, 1),
    (106, '2024-01-15', 'concluido', 1, 1, 1, 1),
    (107, '2024-12-15', 'concluido', 1, 1, 1, 1);

insert into transacional.itens_pedido values
    (101, 1, 1, 2, 50, 10),
    (101, 2, 2, 1, 30, 0),
    (102, 1, 3, 1, 400, 0),
    (103, 1, 1, 1, 80, 0),
    (104, 1, 2, 3, 50, 0),
    (105, 1, 1, 1, 300, 0),
    (106, 1, 1, 1, 100, 0),
    (107, 1, 1, 1, 50, 0);

insert into transacional.metas_faturamento
select mes.mes_referencia, regiao.id_regiao,
    case
        when mes.mes_referencia = date '2025-01-01' and regiao.id_regiao = 1 then 400
        when mes.mes_referencia = date '2025-01-01' and regiao.id_regiao = 2 then 200
        when mes.mes_referencia = date '2025-02-01' and regiao.id_regiao = 1 then 500
        else 100
    end
from analitico.dim_meses as mes
cross join transacional.regioes as regiao;

insert into analitico.dim_regioes select id_regiao, nome_regiao from transacional.regioes;
insert into analitico.dim_localidades select id_localidade, sigla_uf, nome_uf, id_regiao from transacional.localidades;
insert into analitico.dim_categorias select id_categoria, nome_categoria from transacional.categorias;
insert into analitico.dim_produtos select id_produto, nome_produto from transacional.produtos;
insert into analitico.dim_clientes select id_cliente, data_cadastro from transacional.clientes;
insert into analitico.dim_vendedores select id_vendedor, nome_vendedor from transacional.vendedores;
insert into analitico.dim_canais select id_canal, nome_canal from transacional.canais;
insert into analitico.fato_metas select mes_referencia, id_regiao, valor_meta from transacional.metas_faturamento;
insert into analitico.fato_vendas (
    id_pedido, numero_item, data_venda, mes_referencia, id_regiao, id_localidade, id_cliente,
    id_vendedor, id_canal, id_produto, id_categoria, situacao_pedido, quantidade, preco_unitario, valor_desconto
)
select
    pedido.id_pedido, item.numero_item, pedido.data_venda, calendario.mes_referencia,
    localidade.id_regiao, pedido.id_localidade, pedido.id_cliente, pedido.id_vendedor,
    pedido.id_canal, item.id_produto, produto.id_categoria, pedido.situacao_pedido,
    item.quantidade, item.preco_unitario, item.valor_desconto
from transacional.itens_pedido as item
join transacional.pedidos as pedido using (id_pedido)
join transacional.produtos as produto using (id_produto)
join transacional.localidades as localidade on localidade.id_localidade = pedido.id_localidade
join analitico.dim_calendario as calendario on calendario.data = pedido.data_venda;
