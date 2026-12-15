"""Carga inicial de dados sintéticos do projeto BI de Vendas (PostgreSQL).
Uso: python src/bi_vendas/gerar_dados.py
Dependência: psycopg[binary]
Não contém credenciais. Não apaga nem sobrescreve dados existentes.
"""
from collections import defaultdict
from datetime import date, timedelta
from decimal import Decimal
from getpass import getpass
from random import Random
import socket

SEMENTE = 42
N_CLIENTES = 15_000
N_PEDIDOS = 40_000
N_VENDEDORES = 60
PROJETO = 'pyfglibjbjgsrjzqjsgf'
HOST = 'aws-1-us-east-2.pooler.supabase.com'
PORTA = 5432
REGIOES = [(1, 'Norte'), (2, 'Nordeste'), (3, 'Centro-Oeste'), (4, 'Sudeste'), (5, 'Sul')]
UFS = [
    ('AC','Acre',1), ('AP','Amapá',1), ('AM','Amazonas',1), ('PA','Pará',1), ('RO','Rondônia',1), ('RR','Roraima',1), ('TO','Tocantins',1),
    ('AL','Alagoas',2), ('BA','Bahia',2), ('CE','Ceará',2), ('MA','Maranhão',2), ('PB','Paraíba',2), ('PE','Pernambuco',2), ('PI','Piauí',2), ('RN','Rio Grande do Norte',2), ('SE','Sergipe',2),
    ('DF','Distrito Federal',3), ('GO','Goiás',3), ('MT','Mato Grosso',3), ('MS','Mato Grosso do Sul',3),
    ('ES','Espírito Santo',4), ('MG','Minas Gerais',4), ('RJ','Rio de Janeiro',4), ('SP','São Paulo',4),
    ('PR','Paraná',5), ('RS','Rio Grande do Sul',5), ('SC','Santa Catarina',5),
]
# Categoria, faixa de preço em reais, famílias de produtos fictícios.
CATALOGO = [
    ('Eletrônicos', 50, 2800, ['Fone', 'Monitor', 'Teclado', 'Mouse', 'Caixa de som', 'Webcam', 'Tablet', 'Carregador', 'Roteador', 'SSD']),
    ('Casa e decoração', 20, 900, ['Luminária','Almofada','Tapete','Cortina','Vaso','Espelho','Quadro','Relógio','Prateleira','Organizador']),
    ('Moda', 25, 350, ['Camiseta','Calça','Jaqueta','Camisa','Bermuda','Vestido','Saia','Blusa','Moletom','Boné']),
    ('Esporte', 25, 750, ['Bola','Tênis esportivo','Halter','Corda','Colchonete','Garrafa','Mochila','Luva','Faixa','Raquete']),
    ('Beleza', 15, 220, ['Shampoo','Condicionador','Sabonete','Hidratante','Perfume','Creme facial','Escova','Sérum','Protetor solar','Máscara capilar']),
    ('Papelaria', 8, 110, ['Caderno','Caneta','Lápis','Agenda','Estojo','Régua','Pasta','Marcador','Bloco','Planner']),
    ('Brinquedos', 20, 450, ['Quebra-cabeça','Boneco','Carrinho','Jogo','Blocos','Pelúcia','Kit pintura','Pião','Massinha','Fantoche']),
    ('Cozinha', 15, 700, ['Panela','Frigideira','Copo','Prato','Talher','Tábua','Garrafa térmica','Pote','Assadeira','Chaleira']),
    ('Pet shop', 12, 250, ['Coleira','Guia','Comedouro','Bebedouro','Cama','Brinquedo pet','Escova pet','Tapete pet','Caixa transporte','Peitoral']),
    ('Ferramentas', 20, 850, ['Martelo','Alicate','Chave','Trena','Furadeira','Serrote','Nível','Broca','Lanterna','Caixa ferramentas']),
]
CANAIS = [(1,'Loja física'), (2,'E-commerce'), (3,'Marketplace'), (4,'Televendas')]
MESES = [date(2024 + i//12, 1+i%12, 1) for i in range(18)]
TABELAS = {
    'regioes': 'id_regiao,nome_regiao',
    'localidades': 'id_localidade,sigla_uf,nome_uf,id_regiao',
    'categorias': 'id_categoria,nome_categoria',
    'produtos': 'id_produto,nome_produto,id_categoria',
    'clientes': 'id_cliente,data_cadastro,id_localidade',
    'vendedores': 'id_vendedor,nome_vendedor',
    'canais': 'id_canal,nome_canal',
    'pedidos': 'id_pedido,data_venda,situacao_pedido,id_cliente,id_vendedor,id_canal,id_localidade',
    'itens_pedido': 'id_pedido,numero_item,id_produto,quantidade,preco_unitario,valor_desconto',
    'metas_faturamento': 'mes_referencia,id_regiao,valor_meta',
}
DIMENSOES = {
    'regioes': 'id_regiao,nome_regiao', 'localidades': 'id_localidade,sigla_uf,nome_uf,id_regiao',
    'categorias': 'id_categoria,nome_categoria', 'produtos': 'id_produto,nome_produto',
    'clientes': 'id_cliente,data_cadastro', 'vendedores': 'id_vendedor,nome_vendedor', 'canais': 'id_canal,nome_canal',
}


def gerar():
    rng = Random(SEMENTE)
    localidades = [(i, *uf) for i, uf in enumerate(UFS, 1)]
    categorias = [(i, cat[0]) for i, cat in enumerate(CATALOGO, 1)]
    produtos, precos = [], {}
    for cid, (_, minimo, maximo, familias) in enumerate(CATALOGO, 1):
        for familia in familias:
            for variante in ['Essencial', 'Plus', 'Premium', 'Compacto', 'Classic']:
                pid = len(produtos)+1
                produtos.append((pid, f'{familia} {variante}', cid))
                precos[pid] = rng.randint(minimo*100, maximo*100)
    # Distribuição regional desigual, mas todas as UFs estão presentes.
    pesos_regiao = {1: 8, 2: 21, 3: 10, 4: 43, 5: 18}
    pesos_uf = [pesos_regiao[r] / sum(u[2] == r for u in UFS) for _,_,r in UFS]
    clientes = [(i, date(2022,1,1)+timedelta(days=rng.randrange(730)),
                 i if i <= 27 else rng.choices(range(1,28), weights=pesos_uf)[0])
                for i in range(1, N_CLIENTES+1)]
    vendedores = [(i, f'Vendedor {i:03d}') for i in range(1,N_VENDEDORES+1)]
    # Sazonalidade e crescimento para produzir séries temporais interessantes.
    pesos_mes = [(1 + i*.025) * {11:1.5,12:1.35,1:.82}.get(m.month,1) for i,m in enumerate(MESES)]
    meses_sorteados = rng.choices(MESES, weights=pesos_mes, k=N_PEDIDOS)
    datas = []
    for m in meses_sorteados:
        prox = date(m.year + (m.month == 12), m.month % 12 + 1, 1)
        datas.append(m + timedelta(days=rng.randrange((prox-m).days)))
    datas.sort()
    pedidos, itens = [], []
    pesos_produtos = [1/(1+(i%50)/12) for i in range(500)]
    # Clientes frequentes simulam recompra; os outros permanecem no cadastro.
    for i, dia in enumerate(datas, 1):
        cid = rng.randint(1, N_CLIENTES if rng.random() < .65 else 3500)
        uf = clientes[cid-1][2]
        canal = rng.choices([1,2,3,4], weights=[44,35,16,5])[0]
        status = 'cancelado' if rng.random() < .05 else 'concluido'
        pedidos.append((i,dia,status,cid,rng.randint(1,N_VENDEDORES),canal,uf))
        n = rng.choices([1,2,3,4], weights=[52,28,15,5])[0]
        for j in range(1,n+1):
            pid = rng.choices(range(1,501),weights=pesos_produtos)[0]
            qtd = rng.choices([1,2,3,4,5],weights=[67,22,7,3,1])[0]
            centavos = precos[pid] * rng.randint(95,105) // 100
            desconto = qtd*centavos*rng.choices([0,5,10,15,20],weights=[45,20,20,10,5])[0]//100
            itens.append((i,j,pid,qtd,Decimal(centavos)/100,Decimal(desconto)/100))
    # Metas independentes das vendas observadas: orçamento comercial fictício.
    # Estimativa por região e mês, com sazonalidade e variação planejada.
    metas = []
    for i, m in enumerate(MESES):
        total_planejado = Decimal(str(round(1_700_000 * pesos_mes[i], 2)))
        for rid, _ in REGIOES:
            meta = (total_planejado * Decimal(pesos_regiao[rid])/100 * Decimal(rng.randint(85,115))/100).quantize(Decimal('.01'))
            metas.append((m,rid,meta))
    dados = dict(regioes=REGIOES,localidades=localidades,categorias=categorias,produtos=produtos,clientes=clientes,
                 vendedores=vendedores,canais=CANAIS,pedidos=pedidos,itens_pedido=itens,metas_faturamento=metas)
    validar(dados)
    return dados


def validar(d):
    assert len(d['regioes']) == 5 and len(d['localidades']) == 27
    assert len(d['clientes']) == N_CLIENTES and len(d['produtos']) == 500
    assert len(d['pedidos']) == N_PEDIDOS and len(d['metas_faturamento']) == 90
    assert {(m,r) for m,r,_ in d['metas_faturamento']} == {(m,r) for m in MESES for r,_ in REGIOES}
    pedidos = {p[0]:p for p in d['pedidos']}
    assert len(pedidos) == N_PEDIDOS and {i[0] for i in d['itens_pedido']} == set(pedidos)
    assert len({i[:2] for i in d['itens_pedido']}) == len(d['itens_pedido'])
    assert all(d['clientes'][p[3]-1][1] <= p[1] and d['clientes'][p[3]-1][2] == p[6] for p in pedidos.values())
    assert all(0 < q and 0 < p and 0 <= desc <= q*p for _,_,_,q,p,desc in d['itens_pedido'])


def carregar(senha, dados):
    import psycopg
    # Todas as etapas são executadas em uma transação: falhas desfazem a carga inteira.
    print('Conectando ao PostgreSQL...', flush=True)
    # Resolve o host no Python, sem depender da interpretação de uma URI.
    enderecos = list(dict.fromkeys(info[4][0] for info in socket.getaddrinfo(HOST, PORTA, socket.AF_INET, socket.SOCK_STREAM)))
    print(f'DNS: {len(enderecos)} endereço(s) IPv4 localizado(s).', flush=True)
    with psycopg.connect(host=','.join([HOST]*len(enderecos)), hostaddr=','.join(enderecos),
                         port=PORTA, dbname='postgres', user=f'postgres.{PROJETO}',
                         password=senha, sslmode='require', connect_timeout=15) as conn:
        print('Conexão estabelecida. Iniciando carga...', flush=True)
        with conn.cursor() as cur:
            for tabela in TABELAS:
                cur.execute(f'SELECT EXISTS (SELECT 1 FROM transacional.{tabela})')
                if cur.fetchone()[0]:
                    raise RuntimeError(f'transacional.{tabela} já contém dados; carga cancelada sem apagar nada.')
            for tabela in [*(f'dim_{t}' for t in DIMENSOES), 'fato_vendas', 'fato_metas']:
                cur.execute(f'SELECT EXISTS (SELECT 1 FROM analitico.{tabela})')
                if cur.fetchone()[0]:
                    raise RuntimeError(f'analitico.{tabela} já contém dados; carga cancelada.')
            for tabela, colunas in TABELAS.items():
                with cur.copy(f'COPY transacional.{tabela} ({colunas}) FROM STDIN') as copy:
                    for linha in dados[tabela]:
                        copy.write_row(linha)
                print(f'Transacional: {tabela} — {len(dados[tabela]):,} registros')
            for tabela, colunas in DIMENSOES.items():
                cur.execute(f'INSERT INTO analitico.dim_{tabela} ({colunas}) SELECT {colunas} FROM transacional.{tabela}')
            cur.execute('''INSERT INTO analitico.fato_vendas
                (id_pedido,numero_item,data_venda,mes_referencia,id_regiao,id_localidade,id_cliente,id_vendedor,id_canal,id_produto,id_categoria,situacao_pedido,quantidade,preco_unitario,valor_desconto)
                SELECT p.id_pedido,i.numero_item,p.data_venda,date_trunc('month',p.data_venda::timestamp)::date,
                       l.id_regiao,p.id_localidade,p.id_cliente,p.id_vendedor,p.id_canal,i.id_produto,pr.id_categoria,
                       p.situacao_pedido,i.quantidade,i.preco_unitario,i.valor_desconto
                FROM transacional.itens_pedido i JOIN transacional.pedidos p USING (id_pedido)
                JOIN transacional.localidades l ON l.id_localidade=p.id_localidade
                JOIN transacional.produtos pr ON pr.id_produto=i.id_produto''')
            cur.execute('''INSERT INTO analitico.fato_metas (mes_referencia,id_regiao,valor_meta)
                SELECT mes_referencia,id_regiao,valor_meta FROM transacional.metas_faturamento''')
            for tabela in DIMENSOES:
                cur.execute(f'SELECT count(*) FROM analitico.dim_{tabela}')
                if cur.fetchone()[0] != len(dados[tabela]):
                    raise RuntimeError(f'Dimensão {tabela} divergente')
            cur.execute('''SELECT (SELECT count(*) FROM analitico.fato_vendas),
                (SELECT count(*) FROM analitico.fato_metas),
                (SELECT coalesce(sum(valor_faturamento),0) FROM analitico.fato_vendas),
                (SELECT coalesce(sum(i.quantidade*i.preco_unitario-i.valor_desconto),0) FROM transacional.itens_pedido i JOIN transacional.pedidos p USING(id_pedido) WHERE p.situacao_pedido='concluido')''')
            n_itens,n_metas,faturamento,origem = cur.fetchone()
            if n_itens != len(dados['itens_pedido']) or n_metas != 90 or faturamento != origem:
                raise RuntimeError('Falha na reconciliação dos dados.')
        conn.commit()
    print(f'Carga concluída: {N_PEDIDOS:,} pedidos, {n_itens:,} itens, {n_metas} metas.')
    print(f'Faturamento fictício reconciliado: R$ {faturamento:,.2f}')


if __name__ == '__main__':
    dados = gerar()
    print('Geração sintética validada:', {k:len(v) for k,v in dados.items()})
    senha = getpass('Digite somente a senha do banco PostgreSQL (entrada oculta): ')
    if not senha:
        raise SystemExit('Senha vazia. Carga cancelada.')
    try:
        carregar(senha,dados)
    except Exception as exc:
        # Evita imprimir a URI ou credenciais em mensagens de erro.
        print(f'Carga interrompida: {type(exc).__name__}. Nenhum lote parcial deve ser gravado.')
        # Exibe diagnóstico útil sem imprimir a URI, a senha ou o texto bruto do driver.
        detalhe = str(exc).lower()
        motivos = [
            (('password authentication failed', 'authentication failed', 'invalid password', 'wrong password'), 'Autenticação recusada. Confira a senha do PostgreSQL e a codificação dos caracteres especiais na URI.'),
            (('tenant or user not found', 'tenant not found', 'user not found'), 'Usuário ou projeto não localizado pelo pooler. Copie novamente a URI do Session pooler.'),
            (('could not translate host name', 'getaddrinfo', 'name or service not known', 'no such host', 'nodename nor servname', '11001', '11002'), 'Falha de DNS ao localizar o servidor.'),
            (('statement timeout', 'canceling statement due to'), 'O servidor interrompeu uma consulta por timeout ou cancelamento.'),
            (('timeout', 'timed out'), 'Tempo limite de conexão ou comunicação excedido. Confira a rede e a disponibilidade do banco.'),
            (('certificate', 'ssl', 'tls'), 'Falha na negociação SSL/TLS com o banco.'),
            (('connection refused', 'network is unreachable', 'no route to host'), 'Conexão recusada ou rede indisponível.'),
            (('server closed the connection', 'connection is closed', 'connection lost', 'connection reset', 'unexpected eof'), 'A conexão com o servidor foi encerrada durante a operação.'),
            (('invalid percent', 'invalid uri', 'invalid connection', 'invalid dsn'), 'Formato da URI inválido. Confira a string do Session pooler.'),
            (('permission denied', 'insufficient privilege'), 'O usuário não tem permissão para executar uma operação.'),
        ]
        motivo = next((msg for termos, msg in motivos if any(t in detalhe for t in termos)), None)
        if motivo:
            print('Diagnóstico:', motivo)
        elif isinstance(exc, RuntimeError):
            print(str(exc))
        else:
            # O texto bruto pode conter informações de conexão; não o exibe.
            print('Diagnóstico: causa não identificada automaticamente.')
        if getattr(exc, 'sqlstate', None):
            print('SQLSTATE:', exc.sqlstate)
        raise SystemExit(1) from None
