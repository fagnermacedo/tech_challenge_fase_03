-- Tech Challenge - Fase 3
-- Scripts SQL para AWS Athena
-- Criacao do banco/tabela e queries analíticas com resultados de referência.
--
-- Como usar:
-- 1. Substitua SEU-BUCKET pelo nome real do bucket no script de criacao.
-- 2. Execute o script da secao 1 e valide a carga pela secao 2.
-- 3. Rode cada query da secao 3 e compare com o resultado de referência.
-- 4. Os resultados de referência foram calculados sobre o CSV fornecido.
--    Se o resultado for diferente, revise a carga da tabela.
--
-- As queries usam sintaxe compatível com Athena.
-- O banco se chama churn_bancario e a tabela clientes.
-- Prefixos numericos em faixas mantem a ordem correta no ORDER BY.
--
-- Em todas as queries por grupo, pct_churn =
-- clientes que sairam / total de clientes do grupo * 100.

-- ============================================================================
-- 1. Criacao do banco e da tabela
-- ============================================================================

CREATE DATABASE IF NOT EXISTS churn_bancario;

CREATE EXTERNAL TABLE IF NOT EXISTS churn_bancario.clientes (
  customer_id       BIGINT,
  credit_score      INT,
  country           STRING,
  gender            STRING,
  age               INT,
  tenure            INT,
  balance           DOUBLE,
  products_number   INT,
  credit_card       INT,
  active_member     INT,
  estimated_salary  DOUBLE,
  churn             INT
)
ROW FORMAT DELIMITED
  FIELDS TERMINATED BY ','
STORED AS TEXTFILE
LOCATION 's3://SEU-BUCKET/dados/churn/'
TBLPROPERTIES ('skip.header.line.count' = '1');

-- Utilizamos código SQL para a criação da tabela, pois o processo, através da interface gráfica
-- do Athena, apresentou erro ao tentar criar o Banco de Dados/ tabelas.
-- Alternativa caso a tabela venha com colunas nulas:
-- substitua o ROW FORMAT da tabela acima pelo OpenCSVSerde.
-- Com essa alternativa, todas as colunas ficam como STRING e as queries
-- precisam usar CAST para operar com valores numericos.
--
-- ROW FORMAT SERDE 'org.apache.hadoop.hive.serde2.OpenCSVSerde'
-- WITH SERDEPROPERTIES ('separatorChar' = ',', 'quoteChar' = '"')

-- ============================================================================
-- 2. Validacao da carga
-- ============================================================================

SELECT *
FROM churn_bancario.clientes
LIMIT 10;

SELECT COUNT(*) AS total
FROM churn_bancario.clientes;

-- Esperado: 10000

-- ============================================================================
-- 3. Queries analiticas
-- ============================================================================

-- Pergunta 1
-- Quantos clientes estao presentes no dataset?

SELECT
  COUNT(*)                    AS total_clientes,
  COUNT(DISTINCT customer_id) AS clientes_unicos
FROM churn_bancario.clientes;

-- Resultado de referencia:
-- total_clientes | clientes_unicos
-- 10000          | 10000
-- O que observar: confirma o tamanho da base e que customer_id nao se repete.

-- ##############################################################################################

-- Pergunta 2
-- Qual a porcentagem de churn total?
SELECT
  COUNT(*)                                AS total_clientes,
  SUM(churn)                              AS clientes_churn,
  ROUND(100.0 * SUM(churn) / COUNT(*), 2) AS pct_churn
FROM churn_bancario.clientes;


-- Resultado de referencia:
-- total_clientes | clientes_churn | pct_churn
-- 10000          | 2037           | 20.37
-- O que observar: cerca de 1 em cada 5 clientes saiu. Esta e a referencia
-- para comparar os grupos seguintes.

-- ##############################################################################################
-- Pergunta 3
-- Qual a taxa de churn por pais?
SELECT
  country                                 AS pais,
  COUNT(*)                                AS total_clientes,
  SUM(churn)                              AS clientes_churn,
  ROUND(100.0 * SUM(churn) / COUNT(*), 2) AS pct_churn
FROM churn_bancario.clientes
GROUP BY country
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
  gender                                  AS genero,
  COUNT(*)                                AS total_clientes,
  SUM(churn)                              AS clientes_churn,
  ROUND(100.0 * SUM(churn) / COUNT(*), 2) AS pct_churn
FROM churn_bancario.clientes
GROUP BY gender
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
    WHEN age < 30 THEN '1. Ate 29 anos'
    WHEN age < 40 THEN '2. 30 a 39 anos'
    WHEN age < 50 THEN '3. 40 a 49 anos'
    WHEN age < 60 THEN '4. 50 a 59 anos'
    ELSE               '5. 60 anos ou mais'
  END                                     AS faixa_etaria,
  COUNT(*)                                AS total_clientes,
  SUM(churn)                              AS clientes_churn,
  ROUND(100.0 * SUM(churn) / COUNT(*), 2) AS pct_churn
FROM churn_bancario.clientes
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
    WHEN balance = 0       THEN '1. Saldo zero'
    WHEN balance <= 100181.975 THEN '2. Quartil 1'
    WHEN balance <= 119839.69  THEN '3. Quartil 2'
    WHEN balance <= 139512.29  THEN '4. Quartil 3'
    ELSE                           '5. Quartil 4'
  END                                     AS faixa_saldo,
  MIN(balance)                            AS saldo_minimo,
  MAX(balance)                            AS saldo_maximo,
  COUNT(*)                                AS total_clientes,
  SUM(churn)                              AS clientes_churn,
  ROUND(100.0 * SUM(churn) / COUNT(*), 2) AS pct_churn
FROM churn_bancario.clientes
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
  CASE WHEN churn = 1 THEN 'Saiu' ELSE 'Permaneceu' END AS situacao,
  COUNT(*)                                               AS total_clientes,
  ROUND(AVG(balance), 2)                                 AS saldo_medio
FROM churn_bancario.clientes
GROUP BY churn
ORDER BY churn DESC;
-- Resultado de referencia:
-- situacao   | total_clientes | saldo_medio
-- Saiu       | 2037           | 91108.54
-- Permaneceu | 7963           | 72745.30
-- O que observar: quem saiu tinha, em media, saldo mais alto que quem ficou.

-- ##############################################################################################

-- Pergunta 7
-- Qual e a relacao entre o numero de produtos e o churn?
SELECT
  products_number                         AS qtd_produtos,
  COUNT(*)                                AS total_clientes,
  SUM(churn)                              AS clientes_churn,
  ROUND(100.0 * SUM(churn) / COUNT(*), 2) AS pct_churn
FROM churn_bancario.clientes
GROUP BY products_number
ORDER BY products_number;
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
  CASE WHEN active_member = 1 THEN 'Ativo' ELSE 'Inativo' END AS situacao,
  COUNT(*)                                                     AS total_clientes,
  SUM(churn)                                                   AS clientes_churn,
  ROUND(100.0 * SUM(churn) / COUNT(*), 2)                      AS pct_churn
FROM churn_bancario.clientes
GROUP BY active_member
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
    WHEN credit_score < 500 THEN '1. Ate 499'
    WHEN credit_score < 600 THEN '2. 500 a 599'
    WHEN credit_score < 700 THEN '3. 600 a 699'
    WHEN credit_score < 800 THEN '4. 700 a 799'
    ELSE                         '5. 800 ou mais'
  END                                     AS faixa_credit_score,
  COUNT(*)                                AS total_clientes,
  SUM(churn)                              AS clientes_churn,
  ROUND(100.0 * SUM(churn) / COUNT(*), 2) AS pct_churn
FROM churn_bancario.clientes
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
  CASE WHEN churn = 1 THEN 'Saiu' ELSE 'Permaneceu' END AS situacao,
  COUNT(*)                                               AS total_clientes,
  ROUND(AVG(estimated_salary), 2)                        AS salario_medio_estimado,
  ROUND(MIN(estimated_salary), 2)                        AS salario_minimo,
  ROUND(MAX(estimated_salary), 2)                        AS salario_maximo
FROM churn_bancario.clientes
GROUP BY churn
ORDER BY churn DESC;

-- Resultado de referencia:
-- situacao   | total_clientes | salario_medio_estimado | salario_minimo | salario_maximo
-- Saiu       | 2037           | 101465.68              | 11.58          | 199808.10
-- Permaneceu | 7963           | 99738.39               | 90.07          | 199992.48
-- O que observar: as medias sao proximas (diferenca de cerca de 1.7 mil em
-- aproximadamente 100 mil). Salario estimado parece pouco discriminante.


