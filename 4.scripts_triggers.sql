DELIMITER //
CREATE TRIGGER trg_transferencia_ai AFTER INSERT ON transferencia FOR EACH ROW BEGIN
-- Se descuenta el importe de la cuenta origen y se suma a la cuenta destino
UPDATE Cuenta c SET saldo = saldo - NEW.importe WHERE c.id = NEW.id_cuenta_origen;
UPDATE Cuenta c SET saldo = saldo + NEW.importe WHERE c.id = NEW.id_cuenta_destino;
END//
DELIMITER ;

DELIMITER //
CREATE TRIGGER trg_movimiento_ai AFTER INSERT ON movimiento FOR EACH ROW BEGIN
-- RM-05: los ingresos suman y los gastos restan al saldo de la cuenta
UPDATE Cuenta SET saldo = saldo + IF(NEW.tipo = 'ingreso', NEW.importe, -NEW.importe)
	WHERE id = NEW.id_cuenta;
END//
DELIMITER ;


