-- COMPROBAR CLAVES FORANEAS

SELECT
    TABLE_NAME,
    COLUMN_NAME,
    CONSTRAINT_NAME,
    REFERENCED_TABLE_NAME,
    REFERENCED_COLUMN_NAME
FROM information_schema.KEY_COLUMN_USAGE
WHERE TABLE_SCHEMA = 'finanzasPersonales'
  AND REFERENCED_TABLE_NAME IS NOT NULL
ORDER BY TABLE_NAME;

-- COMPROBAR CHECKS

SELECT
    TABLE_NAME,
    CONSTRAINT_NAME,
    CHECK_CLAUSE
FROM information_schema.CHECK_CONSTRAINTS
WHERE CONSTRAINT_SCHEMA = 'finanzasPersonales';

-- COMPROBAR FUNCIONES

SELECT ROUTINE_NAME, ROUTINE_TYPE
FROM information_schema.ROUTINES
WHERE ROUTINE_SCHEMA = 'finanzasPersonales'
  AND ROUTINE_TYPE = 'FUNCTION'
ORDER BY ROUTINE_NAME;

-- COMPROBAR PROCEDIMIENTOS

SELECT ROUTINE_NAME, ROUTINE_TYPE
FROM information_schema.ROUTINES
WHERE ROUTINE_SCHEMA = 'finanzasPersonales'
  AND ROUTINE_TYPE = 'PROCEDURE'
ORDER BY ROUTINE_NAME;

-- COMPROBAR CREACION TRIGGERS

SELECT
    TRIGGER_NAME,
    EVENT_OBJECT_TABLE,
    ACTION_TIMING,
    EVENT_MANIPULATION
FROM information_schema.TRIGGERS
WHERE TRIGGER_SCHEMA = 'finanzasPersonales'
ORDER BY EVENT_OBJECT_TABLE, EVENT_MANIPULATION, ACTION_TIMING;

-- COMPROBAR NUMERO DE TRIGGERS

SELECT COUNT(*) AS total_triggers
FROM information_schema.TRIGGERS
WHERE TRIGGER_SCHEMA = 'finanzasPersonales';

-- COMPROBAR NUEVOS PROCEDURES (DOS EXTRA: LISTAR_USUARIOS_ADMIN Y EVOLUCION_GASTO_CATEGORIA)

SELECT
    ROUTINE_NAME,
    ROUTINE_TYPE
FROM information_schema.ROUTINES
WHERE ROUTINE_SCHEMA = 'finanzasPersonales'
  AND ROUTINE_TYPE = 'PROCEDURE'
ORDER BY ROUTINE_NAME;

-- COMPROBAR CUANTOS REGISTROS HAY EN CADA TABLA

SELECT 'Usuario' AS tabla, COUNT(*) AS registros FROM Usuario
UNION ALL
SELECT 'Cuenta', COUNT(*) FROM Cuenta
UNION ALL
SELECT 'Categoria', COUNT(*) FROM Categoria
UNION ALL
SELECT 'Movimiento', COUNT(*) FROM Movimiento
UNION ALL
SELECT 'Transferencia', COUNT(*) FROM Transferencia
UNION ALL
SELECT 'Presupuesto', COUNT(*) FROM presupuesto;

-- CONSULTAR CUENTAS Y SALDOS

SELECT
    id,
    id_usuario,
    nombre,
    saldo,
    moneda,
    tipo
FROM Cuenta
ORDER BY id;

-- CONSULTAR MOVIMIENTOS REGISTRADOS

SELECT
    id,
    id_cuenta,
    id_categoria,
    importe,
    tipo,
    fecha_movimiento
FROM Movimiento
ORDER BY id;

-- CONSULTAR TRANSFERENCIAS

SELECT *
FROM Transferencia
ORDER BY id;


-- COMPROBAR TRIGGERS DE INSERCION. MODIFICACION, Y ELIMINACION DE UN MOVIMIENTO


START TRANSACTION;

-- Guardamos el saldo inicial de la cuenta 1.
SELECT saldo INTO @saldo_inicial
FROM Cuenta
WHERE id = 1;

-- INSERT: registramos un gasto de 1 euro.
INSERT INTO Movimiento (
    id_categoria, id_cuenta, importe,
    fecha_registro, fecha_movimiento,
    descripcion, metodo_pago, tipo
)
VALUES (
    3, 1, 1.00,
    CURDATE(), CURDATE(),
    'Prueba trigger inserción', 'tarjeta', 'gasto'
);

SET @movimiento_id = LAST_INSERT_ID();

SELECT
    @saldo_inicial AS saldo_inicial,
    saldo AS saldo_tras_insertar,
    @saldo_inicial - 1.00 AS saldo_esperado
FROM Cuenta
WHERE id = 1;

-- UPDATE: modificamos el gasto de 1 a 2 euros.
UPDATE Movimiento
SET importe = 2.00
WHERE id = @movimiento_id;

SELECT
    saldo AS saldo_tras_modificar,
    @saldo_inicial - 2.00 AS saldo_esperado
FROM Cuenta
WHERE id = 1;

-- DELETE: eliminamos el movimiento.
DELETE FROM Movimiento
WHERE id = @movimiento_id;

SELECT
    saldo AS saldo_tras_eliminar,
    @saldo_inicial AS saldo_esperado
FROM Cuenta
WHERE id = 1;

ROLLBACK;


-- COMPROBAR TRIGGERS DE TRANSFERENCIA


START TRANSACTION;

-- Guardamos los saldos iniciales.
SELECT saldo INTO @saldo_origen
FROM Cuenta
WHERE id = 1;

SELECT saldo INTO @saldo_destino
FROM Cuenta
WHERE id = 2;

-- INSERT: transferimos 1 euro.
INSERT INTO Transferencia (
    importe, fecha, concepto,
    id_cuenta_origen, id_cuenta_destino
)
VALUES (
    1.00, CURDATE(), 'Prueba trigger',
    1, 2
);

SET @transferencia_id = LAST_INSERT_ID();

SELECT
    id,
    saldo,
    CASE
        WHEN id = 1 THEN @saldo_origen - 1.00
        WHEN id = 2 THEN @saldo_destino + 1.00
    END AS saldo_esperado
FROM Cuenta
WHERE id IN (1, 2)
ORDER BY id;

-- UPDATE: aumentamos la transferencia a 2 euros.
UPDATE Transferencia
SET importe = 2.00
WHERE id = @transferencia_id;

SELECT
    id,
    saldo,
    CASE
        WHEN id = 1 THEN @saldo_origen - 2.00
        WHEN id = 2 THEN @saldo_destino + 2.00
    END AS saldo_esperado
FROM Cuenta
WHERE id IN (1, 2)
ORDER BY id;

-- DELETE: eliminamos la transferencia.
DELETE FROM Transferencia
WHERE id = @transferencia_id;

SELECT
    id,
    saldo,
    CASE
        WHEN id = 1 THEN @saldo_origen
        WHEN id = 2 THEN @saldo_destino
    END AS saldo_esperado
FROM Cuenta
WHERE id IN (1, 2)
ORDER BY id;

ROLLBACK;


-- COMPROBAR VALIDACIONES DE TRIGGERS BEFORE INSERT


-- CATEGORÍA INCOMPATIBLE (INGRESO COMO GASTO, CATEGORÍA 8 ES NOMINA)

INSERT INTO Movimiento (
    id_categoria, id_cuenta, importe,
    fecha_registro, fecha_movimiento,
    descripcion, metodo_pago, tipo
)
VALUES (
    8, 1, 10.00,
    CURDATE(), CURDATE(),
    'Prueba categoría incompatible', 'tarjeta', 'gasto'
);

-- CUENTA ANTIGUA

INSERT INTO Movimiento (
    id_categoria, id_cuenta, importe,
    fecha_registro, fecha_movimiento,
    descripcion, metodo_pago, tipo
)
VALUES (
    3, 8, 10.00,
    CURDATE(), CURDATE(),
    'Prueba cuenta inactiva', 'tarjeta', 'gasto'
);

-- SALDO INSUFICIENTE

INSERT INTO Movimiento (
    id_categoria, id_cuenta, importe,
    fecha_registro, fecha_movimiento,
    descripcion, metodo_pago, tipo
)
VALUES (
    3, 1, 999999999.00,
    CURDATE(), CURDATE(),
    'Prueba saldo insuficiente', 'tarjeta', 'gasto'
);


-- TRIGGERS DE TRANSFERENCIAS BEFORE INSERT


-- TRANSFERENCIA CON MISMA CUENTA DE ORIGEN Y DESTINO

INSERT INTO Transferencia (
    importe, fecha, concepto,
    id_cuenta_origen, id_cuenta_destino
)
VALUES (
    10.00, CURDATE(), 'Prueba misma cuenta', 1, 1
);

-- MONEDAS DIFERENTES 

INSERT INTO Transferencia (
    importe, fecha, concepto,
    id_cuenta_origen, id_cuenta_destino
)
VALUES (
    10.00, CURDATE(), 'Prueba monedas diferentes', 1, 7
);

-- CUENTA INACTIVA

INSERT INTO Transferencia (
    importe, fecha, concepto,
    id_cuenta_origen, id_cuenta_destino
)
VALUES (
    10.00, CURDATE(), 'Prueba cuenta inactiva', 1, 8
);

-- SALDO INSUFICIENTE

INSERT INTO Transferencia (
    importe, fecha, concepto,
    id_cuenta_origen, id_cuenta_destino
)
VALUES (
    99999.00, CURDATE(), 'Prueba saldo insuficiente', 1, 2
);

-- VALIDAR UPDATE DE MOVIMIENTOS 

-- A CATEGORÍA INCOMPATIBLE

START TRANSACTION;

INSERT INTO Movimiento (
    id_categoria, id_cuenta, importe,
    fecha_registro, fecha_movimiento,
    descripcion, metodo_pago, tipo
)
VALUES (
    3, 1, 1.00,
    CURDATE(), CURDATE(),
    'Prueba UPDATE categoría', 'tarjeta', 'gasto'
);

SET @id_mov = LAST_INSERT_ID();

UPDATE Movimiento
SET tipo = 'ingreso'
WHERE id = @id_mov;

ROLLBACK;

-- CAMBIAR A CUENTA INACTIVA

START TRANSACTION;

INSERT INTO Movimiento (
    id_categoria, id_cuenta, importe,
    fecha_registro, fecha_movimiento,
    descripcion, metodo_pago, tipo
)
VALUES (
    3, 1, 1.00,
    CURDATE(), CURDATE(),
    'Prueba UPDATE cuenta', 'tarjeta', 'gasto'
);

SET @id_mov = LAST_INSERT_ID();

UPDATE Movimiento
SET id_cuenta = 8
WHERE id = @id_mov;

ROLLBACK;

-- AUMENTAR GASTO POR ENCIMA DEL POSIBLE

START TRANSACTION;

INSERT INTO Movimiento (
    id_categoria, id_cuenta, importe,
    fecha_registro, fecha_movimiento,
    descripcion, metodo_pago, tipo
)
VALUES (
    3, 1, 1.00,
    CURDATE(), CURDATE(),
    'Prueba UPDATE saldo', 'tarjeta', 'gasto'
);

SET @id_mov = LAST_INSERT_ID();

UPDATE Movimiento
SET importe = 999999.00
WHERE id = @id_mov;

ROLLBACK;


-- VALIDAR UPDATE DE TRANSFERENCIAS


-- A UNA MISMA  CUENTA

START TRANSACTION;

INSERT INTO Transferencia (
    importe, fecha, concepto,
    id_cuenta_origen, id_cuenta_destino
)
VALUES (
    1.00, CURDATE(), 'Prueba UPDATE misma cuenta', 1, 2
);

SET @id_trans = LAST_INSERT_ID();

UPDATE Transferencia
SET id_cuenta_destino = 1
WHERE id = @id_trans;

ROLLBACK;

-- DE MONEDAS DIFERENTES

START TRANSACTION;

INSERT INTO Transferencia (
    importe, fecha, concepto,
    id_cuenta_origen, id_cuenta_destino
)
VALUES (
    1.00, CURDATE(), 'Prueba UPDATE monedas', 1, 2
);

SET @id_trans = LAST_INSERT_ID();

UPDATE Transferencia
SET id_cuenta_destino = 7
WHERE id = @id_trans;

ROLLBACK;

-- DE CUENTA INACTIVA

START TRANSACTION;

INSERT INTO Transferencia (
    importe, fecha, concepto,
    id_cuenta_origen, id_cuenta_destino
)
VALUES (
    1.00, CURDATE(), 'Prueba UPDATE cuenta inactiva', 1, 2
);

SET @id_trans = LAST_INSERT_ID();

UPDATE Transferencia
SET id_cuenta_destino = 8
WHERE id = @id_trans;

ROLLBACK;

-- DE SALDO INSUFICIENTE

START TRANSACTION;

INSERT INTO Transferencia (
    importe, fecha, concepto,
    id_cuenta_origen, id_cuenta_destino
)
VALUES (
    1.00, CURDATE(), 'Prueba UPDATE saldo', 1, 2
);

SET @id_trans = LAST_INSERT_ID();

UPDATE Transferencia
SET importe = 9999999.00
WHERE id = @id_trans;

ROLLBACK;


-- COMPROBACION DE FUNCIONES:

CALL sp_crear_categoria(2, 'Suscripciones', 'gasto', 'personal', @id_cat_personal);
CALL sp_registrar_usuario('Ana Test', 'ana.test@ejemplo.com', 'secreta123', 'cliente', @nuevo_usuario_id);
CALL sp_crear_presupuesto(2, 4, 80.00, 11, 2026, @nuevo_presupuesto_id);
CALL sp_realizar_transferencia(2, 1, 2, 50.00, '2026-10-12', 'Traspaso a hucha', @nueva_transf_id);
CALL sp_registrar_movimiento(2, 3, 3, 'gasto', 99999.00, '2026-11-05', 'Exceso', 'efectivo', @id_err2); --EL IMPORTE SUPERA AL SALDO
CALL sp_consultar_movimiento(2, 999, '2026-01-01', '2026-12-31', NULL, NULL); --ERROR, LA CUETA CON ID 999 NO EXISTE
CALL sp_registrar_usuario('Pedro', 'pedro@ejemplo.com', '1234', 'cliente', @id_err1); --ERROR: COCNTRASEÑA MUY CORTA
CALL sp_realizar_transferencia(2, 1, 1, 10.00, '2026-11-05', 'Misma cuenta', @id_err3); --ERROR: NO SE PUEDE HACER TRANSFERENCIA A UNA MISMA CUENTA
CALL sp_realizar_transferencia(2, 1, 2, 50.00, '2026-10-12', 'Traspaso a hucha', @nueva_transf_id);
