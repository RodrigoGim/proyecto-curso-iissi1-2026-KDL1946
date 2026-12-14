
-- R.F.08. Evolución del gasto de una categoría
-- Devuelve el gasto de los últimos seis meses naturales, incluido
-- el mes actual. Los meses sin movimientos se muestran con 0.00.
DELIMITER //
CREATE PROCEDURE sp_evolucion_gasto_categoria(
    IN p_id_usuario INT,
    IN p_id_categoria INT
)
BEGIN
    DECLARE v_mes DATE;
    DECLARE v_fin INT DEFAULT 0;
    DECLARE v_gasto DECIMAL(12,2);

    DECLARE cur_meses CURSOR FOR
        SELECT DATE_SUB(
                   CAST(DATE_FORMAT(CURDATE(), '%Y-%m-01') AS DATE),
                   INTERVAL meses.n MONTH
               ) AS mes
        FROM (
            SELECT 5 AS n UNION ALL SELECT 4 UNION ALL SELECT 3
            UNION ALL SELECT 2 UNION ALL SELECT 1 UNION ALL SELECT 0
        ) AS meses
        ORDER BY meses.n DESC;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_fin = 1;

    -- La categoría debe existir, ser de gasto y ser accesible al usuario.
    IF NOT EXISTS (
        SELECT 1
        FROM Categoria
        WHERE id = p_id_categoria
          AND tipo = 'gasto'
          AND (ambito = 'general' OR id_usuario = p_id_usuario)
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'La categoría no existe, no es de gasto o no pertenece al usuario';
    END IF;

    DROP TEMPORARY TABLE IF EXISTS tmp_evolucion_gasto;
    CREATE TEMPORARY TABLE tmp_evolucion_gasto (
        mes DATE NOT NULL,
        categoria VARCHAR(255) NOT NULL,
        gasto DECIMAL(12,2) NOT NULL
    );

    OPEN cur_meses;
    bucle_meses: LOOP
        FETCH cur_meses INTO v_mes;
        IF v_fin = 1 THEN
            LEAVE bucle_meses;
        END IF;

        SELECT COALESCE(SUM(m.importe), 0)
          INTO v_gasto
        FROM Movimiento m
        INNER JOIN Cuenta c ON c.id = m.id_cuenta
        WHERE c.id_usuario = p_id_usuario
          AND m.id_categoria = p_id_categoria
          AND m.tipo = 'gasto'
          AND m.fecha_movimiento >= v_mes
          AND m.fecha_movimiento < DATE_ADD(v_mes, INTERVAL 1 MONTH);

        INSERT INTO tmp_evolucion_gasto (mes, categoria, gasto)
        SELECT v_mes, nombre, v_gasto
        FROM Categoria
        WHERE id = p_id_categoria;
    END LOOP;
    CLOSE cur_meses;

    SELECT DATE_FORMAT(mes, '%Y-%m') AS mes,
           categoria,
           gasto
    FROM tmp_evolucion_gasto
    ORDER BY mes;

    DROP TEMPORARY TABLE IF EXISTS tmp_evolucion_gasto;
END//
DELIMITER ;

-- R.F.09. Listado de usuarios
-- Solo un administrador puede ejecutarlo. No se devuelven saldos,
-- movimientos, presupuestos ni ningún otro dato económico.
DELIMITER //
CREATE PROCEDURE sp_listar_usuarios_admin(IN p_id_usuario INT)
BEGIN
    DECLARE v_rol VARCHAR(255);
    DECLARE v_fin INT DEFAULT 0;
    DECLARE v_id INT;
    DECLARE v_nombre VARCHAR(255);
    DECLARE v_fecha_alta DATE;
    DECLARE v_num_cuentas INT;

    DECLARE cur_usuarios CURSOR FOR
        SELECT id, nombre, fecha_alta
        FROM Usuario
        ORDER BY nombre, id;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_fin = 1;

    SELECT rol INTO v_rol
    FROM Usuario
    WHERE id = p_id_usuario;

    IF v_rol IS NULL OR v_rol <> 'administrador' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Acceso denegado: solo un administrador puede listar usuarios';
    END IF;

    DROP TEMPORARY TABLE IF EXISTS tmp_listado_usuarios;
    CREATE TEMPORARY TABLE tmp_listado_usuarios (
        id_usuario INT NOT NULL,
        nombre VARCHAR(255) NOT NULL,
        fecha_alta DATE NOT NULL,
        numero_cuentas INT NOT NULL
    );

    OPEN cur_usuarios;
    bucle_usuarios: LOOP
        FETCH cur_usuarios INTO v_id, v_nombre, v_fecha_alta;
        IF v_fin = 1 THEN
            LEAVE bucle_usuarios;
        END IF;

        SELECT COUNT(*) INTO v_num_cuentas
        FROM Cuenta
        WHERE id_usuario = v_id;

        INSERT INTO tmp_listado_usuarios
            (id_usuario, nombre, fecha_alta, numero_cuentas)
        VALUES
            (v_id, v_nombre, v_fecha_alta, v_num_cuentas);
    END LOOP;
    CLOSE cur_usuarios;

    SELECT id_usuario, nombre, fecha_alta, numero_cuentas
    FROM tmp_listado_usuarios
    ORDER BY nombre, id_usuario;

    DROP TEMPORARY TABLE IF EXISTS tmp_listado_usuarios;
END//
DELIMITER ;

-- Ejemplos de ejecución (con los datos de prueba del proyecto):
-- CALL sp_evolucion_gasto_categoria(2, 3); -- Evolución de Alimentación para Ana.
-- CALL sp_listar_usuarios_admin(1);       -- Listado solicitado por el administrador.
-- CALL sp_listar_usuarios_admin(2);       -- Debe devolver error por falta de permisos.
