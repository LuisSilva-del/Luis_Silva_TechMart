USE db_techmart;

SHOW TABLES;
SHOW TRIGGERS;
SHOW PROCEDURE STATUS WHERE Db = 'db_techmart';
SHOW FUNCTION STATUS WHERE Db = 'db_techmart';

SELECT id_cliente, nome, fn_classificar_fidelidade_cliente(id_cliente) AS selo
FROM clientes;
