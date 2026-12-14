-- ---------------------------
-- MOVIMIENTOS
-- ---------------------------

-- Comprueba las reglas de negocio incluso si se inserta un movimiento
-- directamente, sin utilizar sp_registrar_movimiento.
DELIMITER //
CREATE TRIGGER trg_movimiento_bi
BEFORE INSERT ON Movimiento
FOR EACH ROW
BEGIN
    DECLARE v_saldo DECIMAL(10,2);
    DECLARE v_activa TINYINT(1);
    DECLARE v_tipo_categoria VARCHAR(255);

    IF NEW.importe IS NULL OR NEW.importe <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'El importe del movimiento debe ser mayor que 0';
    END IF;

    IF NEW.tipo IS NULL OR NEW.tipo NOT IN ('ingreso', 'gasto') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'El tipo del movimiento debe ser ingreso o gasto';
    END IF;

    SELECT saldo, activa INTO v_saldo, v_activa
    FROM Cuenta
    WHERE id = NEW.id_cuenta;

    IF v_activa IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'La cuenta indicada no existe';
    END IF;
    IF v_activa = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'No se pueden registrar movimientos en una cuenta inactiva';
    END IF;

    SELECT tipo INTO v_tipo_categoria
    FROM Categoria
    WHERE id = NEW.id_categoria;

    IF v_tipo_categoria IS NULL OR v_tipo_categoria <> NEW.tipo THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'El tipo del movimiento debe coincidir con el tipo de su categoría';
    END IF;

    IF NEW.tipo = 'gasto' AND NEW.importe > v_saldo THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Saldo insuficiente en la cuenta';
    END IF;
END//
DELIMITER ;

-- Al insertar: ingreso suma y gasto resta.
DELIMITER //
CREATE TRIGGER trg_movimiento_ai
AFTER INSERT ON Movimiento
FOR EACH ROW
BEGIN
    UPDATE Cuenta
    SET saldo = saldo + IF(NEW.tipo = 'ingreso', NEW.importe, -NEW.importe)
    WHERE id = NEW.id_cuenta;
END//
DELIMITER ;

-- Antes de modificar: valida el movimiento resultante teniendo en cuenta
-- que el efecto del movimiento antiguo se deshará primero.
DELIMITER //
CREATE TRIGGER trg_movimiento_bu
BEFORE UPDATE ON Movimiento
FOR EACH ROW
BEGIN
    DECLARE v_saldo DECIMAL(10,2);
    DECLARE v_activa TINYINT(1);
    DECLARE v_tipo_categoria VARCHAR(255);
    DECLARE v_saldo_disponible DECIMAL(12,2);

    IF NEW.importe IS NULL OR NEW.importe <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'El importe del movimiento debe ser mayor que 0';
    END IF;
    IF NEW.tipo IS NULL OR NEW.tipo NOT IN ('ingreso', 'gasto') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'El tipo del movimiento debe ser ingreso o gasto';
    END IF;

    SELECT saldo, activa INTO v_saldo, v_activa
    FROM Cuenta
    WHERE id = NEW.id_cuenta;

    IF v_activa IS NULL OR v_activa = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'La cuenta nueva no existe o está inactiva';
    END IF;

    SELECT tipo INTO v_tipo_categoria
    FROM Categoria
    WHERE id = NEW.id_categoria;
    IF v_tipo_categoria IS NULL OR v_tipo_categoria <> NEW.tipo THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'El tipo del movimiento debe coincidir con el tipo de su categoría';
    END IF;

    -- Saldo que quedaría tras deshacer el movimiento antiguo.
    SET v_saldo_disponible = v_saldo
        - IF(OLD.id_cuenta = NEW.id_cuenta,
             IF(OLD.tipo = 'ingreso', OLD.importe, -OLD.importe),
             0);

    IF NEW.tipo = 'gasto' AND NEW.importe > v_saldo_disponible THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Saldo insuficiente en la cuenta para modificar el movimiento';
    END IF;
END//
DELIMITER ;

-- Al modificar: revierte el efecto antiguo y aplica el nuevo.
DELIMITER //
CREATE TRIGGER trg_movimiento_au
AFTER UPDATE ON Movimiento
FOR EACH ROW
BEGIN
    UPDATE Cuenta
    SET saldo = saldo - IF(OLD.tipo = 'ingreso', OLD.importe, -OLD.importe)
    WHERE id = OLD.id_cuenta;

    UPDATE Cuenta
    SET saldo = saldo + IF(NEW.tipo = 'ingreso', NEW.importe, -NEW.importe)
    WHERE id = NEW.id_cuenta;
END//
DELIMITER ;

-- Al eliminar: deshace el efecto que tuvo el movimiento en el saldo.
DELIMITER //
CREATE TRIGGER trg_movimiento_ad
AFTER DELETE ON Movimiento
FOR EACH ROW
BEGIN
    UPDATE Cuenta
    SET saldo = saldo - IF(OLD.tipo = 'ingreso', OLD.importe, -OLD.importe)
    WHERE id = OLD.id_cuenta;
END//
DELIMITER ;

-- ---------------------------
-- TRANSFERENCIAS
-- ---------------------------

-- Validaciones básicas para evitar transferencias inválidas aunque se
-- inserten directamente y no mediante sp_realizar_transferencia.
DELIMITER //
CREATE TRIGGER trg_transferencia_bi
BEFORE INSERT ON Transferencia
FOR EACH ROW
BEGIN
    DECLARE v_saldo DECIMAL(10,2);
    DECLARE v_activa_origen TINYINT(1);
    DECLARE v_activa_destino TINYINT(1);
    DECLARE v_moneda_origen VARCHAR(3);
    DECLARE v_moneda_destino VARCHAR(3);

    IF NEW.importe IS NULL OR NEW.importe <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'El importe de la transferencia debe ser mayor que 0';
    END IF;
    IF NEW.id_cuenta_origen = NEW.id_cuenta_destino THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'La cuenta origen y destino deben ser distintas';
    END IF;

    SELECT saldo, activa, moneda
      INTO v_saldo, v_activa_origen, v_moneda_origen
    FROM Cuenta WHERE id = NEW.id_cuenta_origen;
    SELECT activa, moneda
      INTO v_activa_destino, v_moneda_destino
    FROM Cuenta WHERE id = NEW.id_cuenta_destino;

    IF v_activa_origen IS NULL OR v_activa_destino IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'La cuenta origen o destino no existe';
    END IF;
    IF v_activa_origen = 0 OR v_activa_destino = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'No se permiten transferencias con cuentas inactivas';
    END IF;
    IF v_moneda_origen <> v_moneda_destino THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Las cuentas deben tener la misma moneda';
    END IF;
    IF NEW.importe > v_saldo THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Saldo insuficiente en la cuenta origen';
    END IF;
END//
DELIMITER ;

-- Al insertar se descuenta del origen y se suma al destino.
DELIMITER //
CREATE TRIGGER trg_transferencia_ai
AFTER INSERT ON Transferencia
FOR EACH ROW
BEGIN
    UPDATE Cuenta SET saldo = saldo - NEW.importe
    WHERE id = NEW.id_cuenta_origen;
    UPDATE Cuenta SET saldo = saldo + NEW.importe
    WHERE id = NEW.id_cuenta_destino;
END//
DELIMITER ;

-- En una modificación se revierten los dos efectos antiguos y se aplican
-- los nuevos, comprobando antes que el nuevo origen puede asumir el cargo.
DELIMITER //
CREATE TRIGGER trg_transferencia_bu
BEFORE UPDATE ON Transferencia
FOR EACH ROW
BEGIN
    DECLARE v_saldo_origen DECIMAL(12,2);
    DECLARE v_activa_origen TINYINT(1);
    DECLARE v_activa_destino TINYINT(1);
    DECLARE v_moneda_origen VARCHAR(3);
    DECLARE v_moneda_destino VARCHAR(3);

    IF NEW.importe IS NULL OR NEW.importe <= 0
       OR NEW.id_cuenta_origen = NEW.id_cuenta_destino THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Datos de transferencia no válidos';
    END IF;

    SELECT saldo, activa, moneda
      INTO v_saldo_origen, v_activa_origen, v_moneda_origen
    FROM Cuenta WHERE id = NEW.id_cuenta_origen;
    SELECT activa, moneda
      INTO v_activa_destino, v_moneda_destino
    FROM Cuenta WHERE id = NEW.id_cuenta_destino;

    IF v_activa_origen IS NULL OR v_activa_destino IS NULL
       OR v_activa_origen = 0 OR v_activa_destino = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'La cuenta origen o destino no existe o está inactiva';
    END IF;
    IF v_moneda_origen <> v_moneda_destino THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Las cuentas deben tener la misma moneda';
    END IF;

    -- Si la cuenta origen nueva coincide con el destino antiguo, al revertir
    -- la transferencia antigua recuperará también ese importe.
    IF NEW.importe > v_saldo_origen
       + IF(OLD.id_cuenta_destino = NEW.id_cuenta_origen, OLD.importe, 0)
       - IF(OLD.id_cuenta_origen = NEW.id_cuenta_origen, OLD.importe, 0) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Saldo insuficiente en la nueva cuenta origen';
    END IF;
END//
DELIMITER ;

DELIMITER //
CREATE TRIGGER trg_transferencia_au
AFTER UPDATE ON Transferencia
FOR EACH ROW
BEGIN
    UPDATE Cuenta SET saldo = saldo + OLD.importe
    WHERE id = OLD.id_cuenta_origen;
    UPDATE Cuenta SET saldo = saldo - OLD.importe
    WHERE id = OLD.id_cuenta_destino;

    UPDATE Cuenta SET saldo = saldo - NEW.importe
    WHERE id = NEW.id_cuenta_origen;
    UPDATE Cuenta SET saldo = saldo + NEW.importe
    WHERE id = NEW.id_cuenta_destino;
END//
DELIMITER ;

DELIMITER //
CREATE TRIGGER trg_transferencia_ad
AFTER DELETE ON Transferencia
FOR EACH ROW
BEGIN
    UPDATE Cuenta SET saldo = saldo + OLD.importe
    WHERE id = OLD.id_cuenta_origen;
    UPDATE Cuenta SET saldo = saldo - OLD.importe
    WHERE id = OLD.id_cuenta_destino;
END//
DELIMITER ;
