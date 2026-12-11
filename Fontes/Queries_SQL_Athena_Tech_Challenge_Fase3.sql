-- Tech Challenge - Fase 3
-- Scripts SQL para AWS Athena
-- Queries analiticas da camada Gold com resultados de referencia.
--
-- Como usar:
-- 1. Confirme que a tabela churn_bancario.clientes_gold foi criada.
-- 2. Valide a tabela pela secao 2.
-- 3. Rode cada query da secao 3 e compare com o resultado de referencia.
-- 4. Os resultados de referência foram calculados sobre o CSV fornecido.
--    Se o resultado for diferente, revise a carga da tabela.
--
-- As queries usam sintaxe compatível com Athena.
-- O banco se chama churn_bancario e as consultas usam clientes_gold.
-- Prefixos numericos em faixas mantem a ordem correta no ORDER BY.
--
-- Em todas as queries por grupo, pct_churn =
-- clientes que sairam / total de clientes do grupo * 100.

-- ============================================================================
-- 1. Pre-requisito: tabela Gold criada
-- ============================================================================

-- A tabela Gold foi materializada a partir da Silver em Parquet.
-- As consultas analiticas abaixo usam os nomes de colunas em portugues:
-- id_cliente, pontuacao_credito, pais, genero, idade,
-- tempo_relacionamento, saldo, quantidade_produtos,
-- possui_cartao_credito, membro_ativo, salario_estimado e evasao.

-- ============================================================================
-- 2. Validacao da tabela Gold
-- ============================================================================

SELECT *
FROM churn_bancario.clientes_gold
LIMIT 10;

SELECT COUNT(*) AS total
FROM churn_bancario.clientes_gold;

-- Esperado: 10.000

-- ============================================================================
-- 3. Queries analiticas
-- ============================================================================

-- Pergunta 1
-- Quantos clientes estao presentes no dataset?

SELECT
  COUNT(*)                    AS total_clientes,
  COUNT(DISTINCT id_cliente)  AS clientes_unicos
FROM churn_bancario.clientes_gold;

-- Resultado de referencia:
-- total_clientes | clientes_unicos
-- 10000          | 10000
-- O que observar: confirma o tamanho da base e que customer_id nao se repete.

-- ##############################################################################################

-- Pergunta 2
-- Qual a porcentagem de churn total?
SELECT
  COUNT(*)                                AS total_clientes,
  SUM(evasao)                             AS clientes_churn,
  ROUND(100.0 * SUM(evasao) / COUNT(*), 2) AS pct_churn
FROM churn_bancario.clientes_gold;


-- Resultado de referencia:
-- total_clientes | clientes_churn | pct_churn
-- 10000          | 2037           | 20.37
-- O que observar: cerca de 1 em cada 5 clientes saiu. Esta e a referencia
-- para comparar os grupos seguintes.

-- ##############################################################################################
-- Pergunta 3
-- Qual a taxa de churn por pais?
SELECT
  pais,
  COUNT(*)                                AS total_clientes,
  SUM(evasao)                             AS clientes_churn,
  ROUND(100.0 * SUM(evasao) / COUNT(*), 2) AS pct_churn
FROM churn_bancario.clientes_gold
GROUP BY pais
ORDER BY pct_churn DESC;
-- Resultado de referencia:
-- pais    | total_clientes | clientes_churn | pct_churn
-- Germany | 2509           | 814            | 32.44
-- Spain   | 2477           | 413            | 16.67
-- France  | 5014           | 810            | 16.15
-- O que observar: a Alemanha tem taxa de churn quase o dobro da Franca e da
-- Espanha, que ficam proximas. A Franca tem mais clientes e pesa mais no total.


-- ##############################################################################################

-- Pergunta 4
-- Existe diferenca significativa de churn entre generos?
SELECT
  genero,
  COUNT(*)                                AS total_clientes,
  SUM(evasao)                             AS clientes_churn,
  ROUND(100.0 * SUM(evasao) / COUNT(*), 2) AS pct_churn
FROM churn_bancario.clientes_gold
GROUP BY genero
ORDER BY pct_churn DESC;
-- Resultado de referencia:
-- genero | total_clientes | clientes_churn | pct_churn
-- Female | 4543           | 1139           | 25.07
-- Male   | 5457           | 898            | 16.46
-- O que observar: mulheres saem mais, com diferenca de cerca de 8.6 pontos
-- percentuais. Os grupos tem tamanhos parecidos.

-- ##############################################################################################

-- Pergunta 5
-- Quais sao as faixas etarias com maior indice de churn?
SELECT
  CASE
    WHEN idade < 30 THEN '1. Ate 29 anos'
    WHEN idade < 40 THEN '2. 30 a 39 anos'
    WHEN idade < 50 THEN '3. 40 a 49 anos'
    WHEN idade < 60 THEN '4. 50 a 59 anos'
    ELSE               '5. 60 anos ou mais'
  END                                     AS faixa_etaria,
  COUNT(*)                                AS total_clientes,
  SUM(evasao)                             AS clientes_churn,
  ROUND(100.0 * SUM(evasao) / COUNT(*), 2) AS pct_churn
FROM churn_bancario.clientes_gold
GROUP BY 1
ORDER BY pct_churn DESC;
-- Resultado de referencia:
-- faixa_etaria       | total_clientes | clientes_churn | pct_churn
-- 4. 50 a 59 anos    | 869            | 487            | 56.04
-- 3. 40 a 49 anos    | 2618           | 806            | 30.79
-- 5. 60 anos ou mais | 526            | 147            | 27.95
-- 2. 30 a 39 anos    | 4346           | 473            | 10.88
-- 1. Ate 29 anos     | 1641           | 124            | 7.56
-- O que observar: o churn sobe ate a faixa de 50 a 59 anos, onde mais da
-- metade saiu, e cai depois dos 60. Clientes ate 39 anos tem churn baixo.

-- ##############################################################################################

-- Pergunta 6 (parte 1)
-- Clientes com maior saldo tendem a sair mais ou menos?
-- Esta consulta usa saldo zero em grupo separado e divide saldos positivos
-- nos mesmos quartis usados por pandas.qcut no notebook.
--
-- Limites interpolados dos quartis positivos no CSV utilizado:
-- Q1 <= 100181.975; Q2 <= 119839.69; Q3 <= 139512.29; Q4 acima de Q3.
-- Como no qcut, os intervalos sao fechados a direita.
SELECT
  CASE
    WHEN saldo = 0       THEN '1. Saldo zero'
    WHEN saldo <= 100181.975 THEN '2. Quartil 1'
    WHEN saldo <= 119839.69  THEN '3. Quartil 2'
    WHEN saldo <= 139512.29  THEN '4. Quartil 3'
    ELSE                           '5. Quartil 4'
  END                                     AS faixa_saldo,
  MIN(saldo)                              AS saldo_minimo,
  MAX(saldo)                              AS saldo_maximo,
  COUNT(*)                                AS total_clientes,
  SUM(evasao)                             AS clientes_churn,
  ROUND(100.0 * SUM(evasao) / COUNT(*), 2) AS pct_churn
FROM churn_bancario.clientes_gold
GROUP BY 1
ORDER BY 1;


-- Resultado de referencia alinhado ao notebook:
-- faixa_saldo | saldo_minimo | saldo_maximo | total_clientes | clientes_churn | pct_churn
-- 1. Saldo zero | 0.00 | 0.00 | 3617 | 500 | 13.82
-- 2. Quartil 1 | 3768.69 | 100169.51 | 1596 | 329 | 20.61
-- 3. Quartil 2 | 100194.44 | 119839.69 | 1596 | 437 | 27.38
-- 4. Quartil 3 | 119852.01 | 139496.35 | 1595 | 404 | 25.33
-- 5. Quartil 4 | 139528.23 | 250898.09 | 1596 | 367 | 22.99
-- O que observar: nao ha relacao linear simples. Saldo zero tem churn menor;
-- os grupos positivos ficam entre aproximadamente 20% e 27%.

-- ##############################################################################################

-- Pergunta 6 (parte 2)
-- Complemento: saldo medio de quem saiu x quem ficou.
-- Esta consulta complementar foi mantida conforme o documento original.
SELECT
  CASE WHEN evasao = 1 THEN 'Saiu' ELSE 'Permaneceu' END AS situacao,
  COUNT(*)                                                AS total_clientes,
  ROUND(AVG(saldo), 2)                                   AS saldo_medio
FROM churn_bancario.clientes_gold
GROUP BY evasao
ORDER BY evasao DESC;
-- Resultado de referencia:
-- situacao   | total_clientes | saldo_medio
-- Saiu       | 2037           | 91108.54
-- Permaneceu | 7963           | 72745.30
-- O que observar: quem saiu tinha, em media, saldo mais alto que quem ficou.

-- ##############################################################################################

-- Pergunta 7
-- Qual e a relacao entre o numero de produtos e o churn?
SELECT
  quantidade_produtos                     AS qtd_produtos,
  COUNT(*)                                AS total_clientes,
  SUM(evasao)                             AS clientes_churn,
  ROUND(100.0 * SUM(evasao) / COUNT(*), 2) AS pct_churn
FROM churn_bancario.clientes_gold
GROUP BY quantidade_produtos
ORDER BY quantidade_produtos;
-- Resultado de referencia:
-- qtd_produtos | total_clientes | clientes_churn | pct_churn
-- 1            | 5084           | 1409           | 27.71
-- 2            | 4590           | 348            | 7.58
-- 3            | 266            | 220            | 82.71
-- 4            | 60             | 60             | 100.00
-- O que observar: padrao nao linear. Os grupos de 3 e 4 produtos tem churn
-- alto, mas sao pequenos (266 e 60 clientes); interpretar com cautela.

-- ##############################################################################################

-- Pergunta 8
-- Clientes ativos tem menor probabilidade de churn?
SELECT
  CASE WHEN membro_ativo = 1 THEN 'Ativo' ELSE 'Inativo' END AS situacao,
  COUNT(*)                                                    AS total_clientes,
  SUM(evasao)                                                 AS clientes_churn,
  ROUND(100.0 * SUM(evasao) / COUNT(*), 2)                   AS pct_churn
FROM churn_bancario.clientes_gold
GROUP BY membro_ativo
ORDER BY pct_churn DESC;
-- Resultado de referencia:
-- situacao | total_clientes | clientes_churn | pct_churn
-- Inativo  | 4849           | 1302           | 26.85
-- Ativo    | 5151           | 735            | 14.27
-- O que observar: clientes inativos saem quase o dobro dos ativos.

-- ##############################################################################################

-- Pergunta 9
-- Existe relacao entre credito e churn? (churn por faixa de credit_score)
SELECT
  CASE
    WHEN pontuacao_credito < 500 THEN '1. Ate 499'
    WHEN pontuacao_credito < 600 THEN '2. 500 a 599'
    WHEN pontuacao_credito < 700 THEN '3. 600 a 699'
    WHEN pontuacao_credito < 800 THEN '4. 700 a 799'
    ELSE                         '5. 800 ou mais'
  END                                     AS faixa_credit_score,
  COUNT(*)                                AS total_clientes,
  SUM(evasao)                             AS clientes_churn,
  ROUND(100.0 * SUM(evasao) / COUNT(*), 2) AS pct_churn
FROM churn_bancario.clientes_gold
GROUP BY 1
ORDER BY 1;
-- Resultado de referencia:
-- faixa_credit_score | total_clientes | clientes_churn | pct_churn
-- 1. Ate 499         | 632            | 150            | 23.73
-- 2. 500 a 599       | 2402           | 510            | 21.23
-- 3. 600 a 699       | 3818           | 753            | 19.72
-- 4. 700 a 799       | 2493           | 496            | 19.90
-- 5. 800 ou mais     | 655            | 128            | 19.54
-- O que observar: a variacao e pequena, de 23.7% na menor faixa a cerca de
-- 19.5% na maior. Credit score sozinho explica pouco.

-- ##############################################################################################

-- Pergunta 10
-- Compare o salario estimado medio entre clientes que sairam e permaneceram.

SELECT
  CASE WHEN evasao = 1 THEN 'Saiu' ELSE 'Permaneceu' END AS situacao,
  COUNT(*)                                                AS total_clientes,
  ROUND(AVG(salario_estimado), 2)                        AS salario_medio_estimado,
  ROUND(MIN(salario_estimado), 2)                        AS salario_minimo,
  ROUND(MAX(salario_estimado), 2)                        AS salario_maximo
FROM churn_bancario.clientes_gold
GROUP BY evasao
ORDER BY evasao DESC;

-- Resultado de referencia:
-- situacao   | total_clientes | salario_medio_estimado | salario_minimo | salario_maximo
-- Saiu       | 2037           | 101465.68              | 11.58          | 199808.10
-- Permaneceu | 7963           | 99738.39               | 90.07          | 199992.48
-- O que observar: as medias sao proximas (diferenca de cerca de 1.7 mil em
-- aproximadamente 100 mil). Salario estimado parece pouco discriminante.


