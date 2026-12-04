/* =====================================================================
   HOMOLOGAÇÃO TÉCNICA: TECHMART CORPORATE SYSTEMS (db_techmart)
   CANDIDATO(A): Luis Miguel Pereira da Silva
   TURMA: 2º EM | DATA: 09/12/2026
   ARQUIVO: 03_sprint3_automacao_seguranca.sql
   ===================================================================== */

USE db_techmart;

-- PARTE 3.1: AUTOMAÇÃO DE PROCESSOS COMERCIAIS

DROP PROCEDURE IF EXISTS sp_aplicar_desconto_categoria;

DELIMITER //

CREATE PROCEDURE sp_aplicar_desconto_categoria(
    IN p_id_categoria INT,
    IN p_percentual_desconto DECIMAL(5,2)
)
BEGIN
    DECLARE v_qtd_remarcada INT DEFAULT 0;

    IF p_percentual_desconto <= 0 OR p_percentual_desconto > 50 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'ERRO DE SEGURANÇA: O desconto deve ser maior que 0% e no máximo 50%.';
    END IF;

    UPDATE produtos
       SET preco_unitario = ROUND(preco_unitario - (preco_unitario * (p_percentual_desconto / 100)), 2)
     WHERE id_categoria = p_id_categoria;

    SET v_qtd_remarcada = ROW_COUNT();

    INSERT INTO log_auditoria_operacoes (tipo_operacao, descricao, usuario_banco)
    VALUES (
        'PROMOCAO_CATEGORIA',
        CONCAT('Desconto de ', p_percentual_desconto, '% aplicado na categoria ID ', p_id_categoria, '. Produtos remarcados: ', v_qtd_remarcada, '.'),
        CURRENT_USER()
    );
END //

DELIMITER ;

DROP FUNCTION IF EXISTS fn_classificar_fidelidade_cliente;

DELIMITER //

CREATE FUNCTION fn_classificar_fidelidade_cliente(p_id_cliente INT)
RETURNS VARCHAR(30)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_total_gasto DECIMAL(10,2) DEFAULT 0.00;

    SELECT COALESCE(SUM(valor_total), 0.00)
      INTO v_total_gasto
      FROM pedidos
     WHERE id_cliente = p_id_cliente;

    IF v_total_gasto > 10000.00 THEN
        RETURN 'DIAMANTE';
    ELSEIF v_total_gasto >= 2000.00 THEN
        RETURN 'OURO';
    ELSEIF v_total_gasto >= 1.00 THEN
        RETURN 'PRATA';
    ELSE
        RETURN 'PROSPECT (SEM COMPRAS)';
    END IF;
END //

DELIMITER ;

-- PARTE 3.2: BLINDAGEM REATIVA DE ESTOQUE E FATURAMENTO (TRIGGERS)

DROP TRIGGER IF EXISTS trg_itens_pedido_before_insert;

DELIMITER //

CREATE TRIGGER trg_itens_pedido_before_insert
BEFORE INSERT ON itens_pedido
FOR EACH ROW
BEGIN
    DECLARE v_estoque_atual INT;
    DECLARE v_preco_tabela DECIMAL(10,2);

    SELECT quantidade_estoque, preco_unitario
      INTO v_estoque_atual, v_preco_tabela
      FROM produtos
     WHERE id_produto = NEW.id_produto;

    IF NEW.quantidade > v_estoque_atual THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'ESTOQUE INSUFICIENTE: Não há unidades suficientes deste produto na prateleira.';
    END IF;

    IF NEW.preco_unitario IS NULL OR NEW.preco_unitario <= 0 THEN
        SET NEW.preco_unitario = v_preco_tabela;
    END IF;
END //

DELIMITER ;

DROP TRIGGER IF EXISTS trg_itens_pedido_after_insert;

DELIMITER //

CREATE TRIGGER trg_itens_pedido_after_insert
AFTER INSERT ON itens_pedido
FOR EACH ROW
BEGIN
    UPDATE produtos
       SET quantidade_estoque = quantidade_estoque - NEW.quantidade
     WHERE id_produto = NEW.id_produto;

    UPDATE pedidos
       SET valor_total = valor_total + (NEW.quantidade * NEW.preco_unitario)
     WHERE id_pedido = NEW.id_pedido;

    INSERT INTO log_auditoria_operacoes (tipo_operacao, descricao, usuario_banco)
    VALUES (
        'BAIXA_ESTOQUE_VENDA',
        CONCAT('Venda registrada: baixa de ', NEW.quantidade, ' un. do produto ID ', NEW.id_produto, ' no pedido ID ', NEW.id_pedido, '.'),
        CURRENT_USER()
    );
END //

DELIMITER ;

DROP TRIGGER IF EXISTS trg_itens_pedido_after_delete;

DELIMITER //

CREATE TRIGGER trg_itens_pedido_after_delete
AFTER DELETE ON itens_pedido
FOR EACH ROW
BEGIN
    UPDATE produtos
       SET quantidade_estoque = quantidade_estoque + OLD.quantidade
     WHERE id_produto = OLD.id_produto;

    UPDATE pedidos
       SET valor_total = valor_total - (OLD.quantidade * OLD.preco_unitario)
     WHERE id_pedido = OLD.id_pedido;

    INSERT INTO log_auditoria_operacoes (tipo_operacao, descricao, usuario_banco)
    VALUES (
        'ESTORNO_DEVOLUCAO_ITEM',
        CONCAT('Item removido: devolução de ', OLD.quantidade, ' un. do produto ID ', OLD.id_produto, ' ao estoque (Pedido ID ', OLD.id_pedido, ').'),
        CURRENT_USER()
    );
END //

DELIMITER ;

-- PARTE 3.3: PERFIS DE ACESSO E SEGURANÇA DA INFORMAÇÃO (DCL)

DROP USER IF EXISTS 'admin_dba'@'localhost';
DROP USER IF EXISTS 'gerente_comercial'@'localhost';
DROP USER IF EXISTS 'operador_pdv'@'localhost';

CREATE USER 'admin_dba'@'localhost' IDENTIFIED BY 'Dba@Tech2026';
GRANT ALL PRIVILEGES ON db_techmart.* TO 'admin_dba'@'localhost' WITH GRANT OPTION;

CREATE USER 'gerente_comercial'@'localhost' IDENTIFIED BY 'Gerente@2026';
GRANT SELECT ON db_techmart.* TO 'gerente_comercial'@'localhost';
GRANT INSERT, UPDATE, DELETE ON db_techmart.produtos TO 'gerente_comercial'@'localhost';
GRANT EXECUTE ON PROCEDURE db_techmart.sp_aplicar_desconto_categoria TO 'gerente_comercial'@'localhost';
GRANT EXECUTE ON FUNCTION db_techmart.fn_classificar_fidelidade_cliente TO 'gerente_comercial'@'localhost';

CREATE USER 'operador_pdv'@'localhost' IDENTIFIED BY 'Pdv@Tech2026';
GRANT SELECT ON db_techmart.produtos TO 'operador_pdv'@'localhost';
GRANT SELECT ON db_techmart.clientes TO 'operador_pdv'@'localhost';
GRANT SELECT, INSERT ON db_techmart.pedidos TO 'operador_pdv'@'localhost';
GRANT SELECT, INSERT ON db_techmart.itens_pedido TO 'operador_pdv'@'localhost';

REVOKE INSERT, UPDATE, DELETE ON db_techmart.produtos FROM 'gerente_comercial'@'localhost';

FLUSH PRIVILEGES;
