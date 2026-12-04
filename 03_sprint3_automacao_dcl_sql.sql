/* =================================================================
   HOMOLOGAÇÃO TÉCNICA: TECHMART CORPORATE SYSTEMS (db_techmart)
   CANDIDATO(A): [Luis Miguel Pereira da Silva]
   TURMA: [2º EM] | DATA: [09/12/2026]
   ARQUIVO: [03_sprint3_dcl.sql]
   ===================================================================== */
   
   USE db_techmart;
   
   DELIMITER //

-- Parte 3.1: Automação de Processos Comerciais

CREATE PROCEDURE sp_aplicar_desconto_categoria(
    IN p_id_categoria INT,
    IN p_percentual DECIMAL(5,2)
)
BEGIN
    DECLARE v_afetados INT DEFAULT 0;

    IF p_percentual <= 0 OR p_percentual >= 100 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Percentual de desconto deve ficar entre 0 e 100';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM categorias WHERE id_categoria = p_id_categoria) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Categoria inexistente';
    END IF;

    UPDATE produtos
    SET preco = ROUND(preco * (1 - p_percentual / 100), 2)
    WHERE id_categoria = p_id_categoria;

    SET v_afetados = ROW_COUNT();

    INSERT INTO log_auditoria_operacoes (tipo_operacao, descricao, usuario_banco)
    VALUES ('DESCONTO_CATEGORIA',
            CONCAT('Desconto de ', p_percentual, '% na categoria ', p_id_categoria,' (', v_afetados, ' produtos)'),
            USER());
END//

-- 2. Classifica o cliente pelo total gasto em pedidos

DROP FUNCTION IF EXISTS fn_classificar_fidelidade_cliente//
CREATE FUNCTION fn_classificar_fidelidade_cliente(p_id_cliente INT)
RETURNS VARCHAR(20)
READS SQL DATA
BEGIN
    DECLARE v_total DECIMAL(12,2);

    SELECT COALESCE(SUM(valor_total), 0.00)
    INTO v_total
    FROM pedidos
    WHERE id_cliente = p_id_cliente;

    IF v_total >= 10000.00 THEN
        RETURN 'Ouro';
    ELSEIF v_total >= 2000.00 THEN
        RETURN 'Prata';
    ELSEIF v_total > 0 THEN
        RETURN 'Bronze';
    END IF;

    RETURN 'Sem histórico';
END//

