-- FUNCIONES
DELIMITER //
CREATE FUNCTION fn_saldo_total(p_id_usuario INT, p_moneda CHAR(3)) 
RETURNS DECIMAL(12,2)
BEGIN
-- R.F.01: saldo total de las cuentas activas del usuario en una moneda
RETURN (SELECT COALESCE(SUM(saldo), 0) FROM Cuenta
	WHERE id_usuario = p_id_usuario AND activa = 1 AND moneda = p_moneda);
END//
DELIMITER ;

DELIMITER//
CREATE FUNCTION fn_tipo_transferencia(p_id_transferencia INT)
RETURNS VARCHAR(10)
BEGIN
  DECLARE v_mismo TINYINT(1);

-- RM-08: INTERNA SI LAS CUENTAS ORIGEN Y DESTINO SON DEL MISMO USUARIO
  SELECT (co.id_usuario = cd.id_usuario) INTO v_mismo
	  FROM Transferencia t
	  JOIN Cuenta co ON co.id = t.id_cuenta_origen
	  JOIN Cuenta cd ON cd.id = t.id_cuenta_destino
	  WHERE t.id = p_id_transferencia;

  RETURN CASE WHEN v_mismo IS NULL THEN NULL
					  	WHEN v_mismo = 1 THEN 'interna'
						  ELSE 'externa' END;
END//
DELIMITER ;

DELIMITER //
CREATE FUNCTION fn_gasto_categoria(p_id_usuario INT,p_id_categoria INT,p_mes INT,p_anio INT)
RETURNS decimal(10,2)
BEGIN
  -- OBTENEMOS LA SUMA TOTAL DE LOS GASTOS DE UNA CATEGORIA EN UN MES Y EN UN AÑO EN ESPECÍFICO
	DECLARE gastoTotal DECIMAL(10,2);
	
	SELECT COALESCE(SUM(m.importe), 0) INTO gastoTotal
	FROM movimiento m
	JOIN cuenta c ON c.id = m.id
	WHERE c.usuarioid = p_id_usuario
	AND m.id_categoria = p_id_categoria
	AND MONTH(m.fecha_movimiento) = p_mes
	AND YEAR(m.fecha_movimiento) = p_anio;
	
	RETURN gastoTotal;
END//
DELIMITER ;

DELIMITER //
CREATE FUNCTION fn_es_cliente(p_id_usuario INT)
RETURNS TINYINT(1)
BEGIN
-- RM-02: DEVUELVE 1 SI EL CLIENTE EXISTE Y POSEE EL ROL CLIENTE
RETURN EXISTS (SELECT 1 FROM Usuario WHERE id = p_id_usuario AND rol = 'cliente');
END//
DELIMITER ;

DELIMITER //
CREATE FUNCTION fn_categoria_accesible(p_id_categoria INT, p_id_usuario INT)
RETURNS TINYINT(1)
BEGIN
-- RM-12: una categoria es accesible si es general o personal del usuario
RETURN EXISTS (SELECT 1 FROM Categoria
	WHERE id = p_id_categoria AND (ambito = 'general' OR id_usuario = p_id_usuario));
END//
DELIMITER ;

DELIMITER //
CREATE FUNCTION fn_saldo_total(p_id_usuario INT, p_moneda CHAR(3)) RETURNS DECIMAL(10,2)
	READS SQL DATA
BEGIN
-- R.F.01: saldo total de las cuentas activas del usuario en una moneda
RETURN (SELECT COALESCE(SUM(saldo), 0) FROM Cuenta
	WHERE id_usuario = p_id_usuario AND activa = 1 AND moneda = p_moneda);
END//
DELIMITER ;

DELIMITER //
CREATE FUNCTION fn_restante_presupuesto(p_id_presupuesto INT)
RETURNS DECIMAL(10,2)
BEGIN
DECLARE v_importe DECIMAL(10,2);
DECLARE v_usuario INT;
DECLARE v_categoria INT;
DECLARE v_mes INT;
DECLARE v_anio INT;

-- RM-15: RESTANTE = IMPORTE - GASTO DE LA CATEGORIA
SELECT importe, id_usuario, id_categoria, mes, anio
	INTO v_importe, v_usuario, v_categoria, v_mes, v_anio
	FROM Presupuesto WHERE id = p_id_presupuesto;

RETURN v_importe - fn_gasto_categoria(v_usuario, v_categoria, v_mes, v_anio);
END//
DELIMITER ;

DELIMITER //
CREATE FUNCTION fn_total_mes(p_id_usuario INT, p_tipo VARCHAR(10), p_mes INT, p_anio INT)
RETURNS DECIMAL(10,2)
BEGIN
-- R.F.03: TOTAL DE INGRESOS O GASTOS DE UN MES DE TODAS LAS CUENTAS DEL USUARIO
RETURN (SELECT COALESCE(SUM(m.importe), 0)
	FROM Movimiento m
	JOIN Cuenta c ON c.id = m.id_cuenta
	WHERE c.id_usuario = p_id_usuario
		AND m.tipo = p_tipo
		AND MONTH(m.fecha_movimiento) = p_mes
		AND YEAR(m.fecha_movimiento) = p_anio);
END//
DELIMITER ;

-- PROCEDIMIENTOS:
DELIMITER //
CREATE PROCEDURE sp_resumen_mensual(IN p_id_usuario INT, IN p_mes INT, IN p_anio INT)
BEGIN
	DECLARE v_ingresos DECIMAL(10,2);
	DECLARE v_gastos DECIMAL(10,2);
	
	IF p_mes NOT BETWEEN 1 AND 12 THEN
		SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'el mes debe estar entre 1 y 12';
	END IF;
	
	SET v_ingresos = fn_total_mes(p_id_usuario, 'ingreso',p_mes,p_anio);
	SET v_gastos =  fn_total_mes(p_id_usuario, 'gasto',p_mes,p_anio);
	
	SELECT v_ingresos AS ingresos, v_gastos AS gastos, v_ingresos - v_gastos AS ahorro;
END//
DELIMITER ;

DELIMITER //
CREATE PROCEDURE sp_consultar_movimiento(IN p_id_usuario INT, IN p_id_cuenta INT, IN p_desde DATE, IN p_hasta DATE, IN p_tipo VARCHAR(10), IN p_id_categoria INT)
BEGIN
	-- VEMOS SI, PRIMERAMENTE, LA CUENTA EXISTE O, DICHA CUENTA NO PERTENECE AL USUARIO.
	
	IF NOT EXISTS (SELECT 1 FROM Cuenta WHERE id = p_id_cuenta AND id_usuario = p_id_usuario) THEN
		SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'R.N.F.01: la cuenta no existe o no pertenece al usuario';
	END IF;
	
	-- CONSULTAMOS LOS MOVIMIENTOS
	
	SELECT m.id, m.fecha_movimiento, m.tipo, m.importe, c.nombre AS categoria, m.descripcion, m.metodo_pago
	FROM Movimiento m
	JOIN Categoria c ON c.id = m.id_categoria
	WHERE m.id_cuenta = p_id_cuenta
		AND m.fecha_movimiento BETWEEN p_desde AND p_hasta
		AND (p_tipo IS NULL OR m.tipo = p_tipo)
		AND (p_id_categoria IS NULL OR m.id_categoria = p_id_categoria)
	ORDER BY m.fecha_movimiento DESC, m.id DESC;sp_consultar_movimiento
END//
DELIMITER ;

DELIMITER //
CREATE PROCEDURE sp_listar_cuentas(IN p_id_usuario INT)
BEGIN
  SELECT id, nombre, tipo, saldo, moneda
	FROM Cuenta
	WHERE id_usuario = p_id_usuario AND activa = 1
	ORDER BY nombre;
END//
DELIMITER ;

DELIMITER //
CREATE PROCEDURE sp_gasto_por_categorias(IN p_id_usuario INT, IN p_mes INT, IN p_anio INT)
BEGIN
	DECLARE v_total DECIMAL(10,2);
	
	-- OBTENEMOS EL GASTO TOTAL DE TODAS LAS CATEGORIAS DEL USUARIO
	
	SET v_total = fn_total_mes(p_id_usuario,'gasto',p_mes,p_anio);
	
	-- AGRUPAMOS LOS GASTOS POR CATEGORIAS, V_TOTAL ES PARA EL PORCENTAJE DEL GASTO DE DICHA CATEGORIA RESPECTO AL TOTAL
	
	SELECT c.nombre AS categoriaNombre,SUM(m.importe) AS total,ROUND(100 * SUM(m.importe) / v_total, 2) AS porcentaje
	FROM Categoria c
	JOIN movimiento m ON m.id_categoria = c.id
	JOIN cuenta cu ON cu.id = m.id_cuenta
	WHERE cu.usuarioid = p_id_usuario
	 AND MONTH(m.fecha_movimiento) = p_mes
	 AND YEAR(m.fecha_movimiento) = p_anio
	GROUP BY c.id, c.nombre
	ORDER BY categoriaNombre DESC;
	
END//
DELIMITER ;

DELIMITER //
CREATE PROCEDURE sp_presupuestos_superados(IN p_id_usuario INT, IN p_mes INT, IN p_anio INT)
BEGIN
-- R.F.06: OBTNER LOS PRESUPUESTOS ACTIVOS QUE HAN SUPERADO LA CANTIDAD PREVISTA
-- Si EL MES Y AÑO SON NULL, SE CALCULAN PARA TODOS LOS PRESUPUESTOS DEL USUARIO
SELECT x.id, x.categoria, x.mes, x.anio, x.previsto, x.gasto_real,
			x.gasto_real - x.previsto AS exceso
	FROM (SELECT p.id, c.nombre AS categoria, p.mes, p.anio, p.importe AS previsto,
							fn_gasto_categoria(p.id_usuario, p.id_categoria, p.mes, p.anio) AS gasto_real
					FROM Presupuesto p
					JOIN Categoria c ON c.id = p.id_categoria
					WHERE p.id_usuario = p_id_usuario
						AND p.activo = 1
						AND (p_mes IS NULL OR p.mes = p_mes)
						AND (p_anio IS NULL OR p.anio = p_anio)) x
	WHERE x.gasto_real > x.previsto
	ORDER BY exceso DESC;
END//
DELIMITER ;

DELIMITER //
CREATE PROCEDURE sp_seguimiento_presupuestos(IN p_id_usuario INT, IN p_mes INT, IN p_anio INT)
BEGIN
-- R.F.05: previsto, gasto real y restante de los presupuestos activos del mes
SELECT p.id, c.nombre AS categoria, p.importe AS previsto,
			fn_gasto_categoria(p.id_usuario, p.id_categoria, p.mes, p.anio) AS gasto_real,
			fn_restante_presupuesto(p.id) AS restante
	FROM Presupuesto p
	JOIN Categoria c ON c.id = p.id_categoria
	WHERE p.id_usuario = p_id_usuario
		AND p.mes = p_mes AND p.anio = p_anio
		AND p.activo = 1
	ORDER BY c.nombre;
END//
DELIMITER ;

DELIMITER //
CREATE PROCEDURE sp_historial_transferencias(IN p_id_usuario INT)
BEGIN

SELECT t.id, t.fecha, t.importe, t.concepto,
			CASE WHEN co.id_usuario = p_id_usuario AND cd.id_usuario = p_id_usuario THEN 'entre mis cuentas'
						WHEN co.id_usuario = p_id_usuario THEN 'enviada'
						ELSE 'recibida' END AS sentido,
			fn_tipo_transferencia(t.id) AS tipo,
			IF(co.id_usuario = p_id_usuario, co.nombre, NULL) AS cuenta_origen,
			IF(cd.id_usuario = p_id_usuario, cd.nombre, NULL) AS cuenta_destino
	FROM Transferencia t
	JOIN Cuenta co ON co.id = t.id_cuenta_origen
	JOIN Cuenta cd ON cd.id = t.id_cuenta_destino
	WHERE co.id_usuario = p_id_usuario OR cd.id_usuario = p_id_usuario
	ORDER BY t.fecha DESC, t.id DESC;
END//
DELIMITER ;

CREATE PROCEDURE `sp_listar_categorias`(IN p_id_usuario INT)
BEGIN

SELECT id, nombre, tipo, ambito
	FROM Categoria
	WHERE ambito = 'general' OR id_usuario = p_id_usuario
	ORDER BY ambito, nombre;
END//
DELIMITER ;

DELIMITER //
CREATE PROCEDURE sp_registrar_usuario(IN p_nombre VARCHAR(100), IN p_email VARCHAR(255), IN p_contrasena VARCHAR(255), IN p_rol VARCHAR(20), OUT p_id_usuario INT)
BEGIN
-- RM-01: EMAIL REPETIDO
DECLARE EXIT HANDLER FOR 1062
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RM-01: ya existe un usuario con ese email';

IF p_nombre IS NULL OR TRIM(p_nombre) = '' OR p_email IS NULL OR TRIM(p_email) = ''
	OR p_contrasena IS NULL OR p_contrasena = '' THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'faltan datos obligatorios: nombre, email o contrasena';
END IF;
IF CHAR_LENGTH(p_contrasena) < 8 THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'la contrasena debe tener al menos 8 caracteres';
END IF;
IF COALESCE(p_rol, 'cliente') NOT IN ('cliente', 'administrador') THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'el rol debe ser cliente o administrador';
END IF;

INSERT INTO Usuario (nombre, contrasena, email, fecha_alta, rol)
	VALUES (TRIM(p_nombre), TRIM(p_contrasena), TRIM(p_email), CURDATE(), COALESCE(p_rol, 'cliente'));
SET p_id_usuario = LAST_INSERT_ID();
END//
DELIMITER ;

DELIMITER //
CREATE PROCEDURE sp_crear_cuenta(IN p_id_usuario INT, IN p_nombre VARCHAR(100), IN p_tipo VARCHAR(20), IN p_saldo_inicial DECIMAL(12,2), IN p_moneda CHAR(3), OUT p_id_cuenta INT)
BEGIN
IF NOT EXISTS (SELECT 1 FROM Usuario WHERE id = p_id_usuario) THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'el usuario no existe';
END IF;
IF NOT fn_es_cliente(p_id_usuario) THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RM-02: el titular de una cuenta debe ser un usuario con rol cliente';
END IF;
IF p_nombre IS NULL OR TRIM(p_nombre) = '' THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'faltan datos obligatorios: nombre de la cuenta';
END IF;
IF p_tipo IS NULL OR p_tipo NOT IN ('corriente', 'efectivo', 'tarjeta', 'ahorro') THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'el tipo de cuenta debe ser corriente, efectivo, tarjeta o ahorro';
END IF;
IF COALESCE(p_saldo_inicial, 0) < 0 THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RM-03: el saldo inicial no puede ser negativo';
END IF;

-- por defecto: saldo 0, moneda EUR y cuenta activa
INSERT INTO Cuenta (nombre, tipo, saldo, fecha_apertura, activa, moneda, id_usuario)
	VALUES (TRIM(p_nombre), p_tipo, COALESCE(p_saldo_inicial, 0), CURDATE(), 1, COALESCE(p_moneda, 'EUR'), p_id_usuario);
SET p_id_cuenta = LAST_INSERT_ID();
END//
DELIMITER ;

DELIMITER //
CREATE PROCEDURE `sp_desactivar_cuenta`(IN p_id_usuario INT, IN p_id_cuenta INT)
BEGIN
DECLARE v_titular INT;

SELECT id_usuario INTO v_titular FROM Cuenta WHERE id = p_id_cuenta;
IF v_titular IS NULL THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'la cuenta no existe';
END IF;
IF v_titular <> p_id_usuario THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'R.N.F.01: la cuenta no pertenece al usuario';
END IF;

-- R.N.07: las cuentas con historial se desactivan, no se borran
UPDATE Cuenta SET activa = 0 WHERE id = p_id_cuenta;
END//
DELIMITER ;

DELIMITER //
CREATE PROCEDURE `sp_crear_categoria`(IN p_id_usuario INT, IN p_nombre VARCHAR(100), IN p_tipo VARCHAR(10), IN p_ambito VARCHAR(10), OUT p_id_categoria INT)
BEGIN
DECLARE v_rol VARCHAR(20);

SELECT rol INTO v_rol FROM Usuario WHERE id = p_id_usuario;
IF v_rol IS NULL THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'el usuario no existe';
END IF;
IF p_nombre IS NULL OR TRIM(p_nombre) = '' THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'faltan datos obligatorios: nombre de la categoria';
END IF;
IF p_tipo IS NULL OR p_tipo NOT IN ('ingreso', 'gasto') THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'el tipo de categoria debe ser ingreso o gasto';
END IF;
IF p_ambito IS NULL OR p_ambito NOT IN ('general', 'personal') THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'el ambito debe ser general o personal';
END IF;

IF p_ambito = 'general' THEN
	-- R.N.08: solo el administrador crea categorias generales
	IF v_rol <> 'administrador' THEN
		SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'R.N.08: solo un administrador puede crear categorias generales';
	END IF;
	-- RM-11: el nombre no puede coincidir con ninguna categoria existente
	IF EXISTS (SELECT 1 FROM Categoria WHERE nombre = TRIM(p_nombre)) THEN
		SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RM-11: ya existe una categoria con ese nombre';
	END IF;
	INSERT INTO Categoria (id_usuario, nombre, tipo, ambito)
		VALUES (NULL, TRIM(p_nombre), p_tipo, 'general');
ELSE
	-- RM-02: las categorias personales son de clientes
	IF v_rol <> 'cliente' THEN
		SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RM-02: el creador de una categoria personal debe ser un usuario con rol cliente';
	END IF;
	-- RM-11: no puede coincidir con una general ni con otra suya
	IF EXISTS (SELECT 1 FROM Categoria
						WHERE nombre = TRIM(p_nombre) AND (ambito = 'general' OR id_usuario = p_id_usuario)) THEN
		SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RM-11: ya existe una categoria con ese nombre';
	END IF;
	INSERT INTO Categoria (id_usuario, nombre, tipo, ambito)
		VALUES (p_id_usuario, TRIM(p_nombre), p_tipo, 'personal');
END IF;
SET p_id_categoria = LAST_INSERT_ID();
END//
DELIMITER ;

DELIMITER //
CREATE PROCEDURE sp_registrar_movimiento(IN p_id_usuario INT, IN p_id_cuenta INT, IN p_id_categoria INT, IN p_tipo VARCHAR(10), IN p_importe DECIMAL(12,2), IN p_fecha DATE, IN p_descripcion VARCHAR(255), IN p_metodo_pago VARCHAR(20), OUT p_id_movimiento INT)
BEGIN
DECLARE v_titular INT;
DECLARE v_activa TINYINT(1);
DECLARE v_saldo DECIMAL(12,2);
DECLARE v_categoria INT;
DECLARE v_tipo_cat VARCHAR(10);
DECLARE EXIT HANDLER FOR SQLEXCEPTION
BEGIN
	ROLLBACK;
	RESIGNAL;
END;

IF p_id_cuenta IS NULL OR p_tipo IS NULL OR p_importe IS NULL OR p_fecha IS NULL THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'faltan datos obligatorios: cuenta, tipo, importe o fecha';
END IF;
IF p_tipo NOT IN ('ingreso', 'gasto') THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'el tipo del movimiento debe ser ingreso o gasto';
END IF;
IF p_importe <= 0 THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RM-04: el importe debe ser mayor que 0';
END IF;
IF p_metodo_pago IS NOT NULL
	AND p_metodo_pago NOT IN ('efectivo', 'tarjeta', 'Bizum', 'transferencia', 'domiciliacion') THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'metodo de pago no valido';
END IF;

START TRANSACTION;

-- R.N.F.03: se bloquea la cuenta para que dos movimientos simultaneos no pierdan ninguna actualizacion del saldo
SELECT id_usuario, activa, saldo INTO v_titular, v_activa, v_saldo
	FROM Cuenta WHERE id = p_id_cuenta FOR UPDATE;

IF v_titular IS NULL THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'la cuenta no existe';
END IF;
IF v_titular <> p_id_usuario THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'R.N.F.01: la cuenta no pertenece al usuario';
END IF;
IF v_activa = 0 THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RM-09: la cuenta esta inactiva y no admite movimientos';
END IF;

-- RM-06: sin categoria se asigna "Otros gastos" u "Otros ingresos"
IF p_id_categoria IS NULL THEN
	SELECT id INTO v_categoria FROM Categoria
		WHERE ambito = 'general' AND nombre = IF(p_tipo = 'gasto', 'Otros gastos', 'Otros ingresos');
ELSE
	SET v_categoria = p_id_categoria;
END IF;

SELECT tipo INTO v_tipo_cat FROM Categoria WHERE id = v_categoria;
IF v_tipo_cat IS NULL THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'la categoria no existe';
END IF;
IF NOT fn_categoria_accesible(v_categoria, p_id_usuario) THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RM-12: la categoria es personal de otro usuario';
END IF;
IF v_tipo_cat <> p_tipo THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RM-06: el tipo del movimiento no coincide con el de su categoria';
END IF;

-- RM-03: un gasto no puede dejar el saldo por debajo de 0
IF p_tipo = 'gasto' AND p_importe > v_saldo THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RM-03: saldo insuficiente en la cuenta';
END IF;

INSERT INTO Movimiento (id_categoria, id_cuenta, tipo, importe, fecha_registro, fecha_movimiento, descripcion, metodo_pago)
	VALUES (v_categoria, p_id_cuenta, p_tipo, p_importe, CURDATE(), p_fecha, p_descripcion, p_metodo_pago);
SET p_id_movimiento = LAST_INSERT_ID();


COMMIT;
END//
DELIMITER ;

DELIMITER //
CREATE PROCEDURE sp_realizar_transferencia(IN p_id_usuario INT, IN p_id_origen INT, IN p_id_destino INT, IN p_importe DECIMAL(12,2), IN p_fecha DATE, IN p_concepto VARCHAR(255), OUT p_id_transferencia INT)
BEGIN
DECLARE v_n INT;
DECLARE v_titular_o INT;
DECLARE v_activa_o TINYINT(1);
DECLARE v_saldo_o DECIMAL(12,2);
DECLARE v_moneda_o CHAR(3);
DECLARE v_activa_d TINYINT(1);
DECLARE v_moneda_d CHAR(3);
DECLARE EXIT HANDLER FOR SQLEXCEPTION
BEGIN
	ROLLBACK;
	RESIGNAL;
END;

IF p_id_origen IS NULL OR p_id_destino IS NULL OR p_importe IS NULL OR p_fecha IS NULL THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'faltan datos obligatorios: cuenta origen, cuenta destino, importe o fecha';
END IF;
IF p_importe <= 0 THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RM-04: el importe debe ser mayor que 0';
END IF;
IF p_id_origen = p_id_destino THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RM-07: la cuenta origen y la cuenta destino deben ser distintas';
END IF;

-- R.N.F.03: la transferencia se hace entera o no se hace
START TRANSACTION;

-- se bloquean las dos cuentas a la vez (siempre en orden de id) para evitar interbloqueos
SELECT COUNT(*) INTO v_n FROM Cuenta WHERE id IN (p_id_origen, p_id_destino) FOR UPDATE;
IF v_n < 2 THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'la cuenta origen o la cuenta destino no existe';
END IF;

SELECT id_usuario, activa, saldo, moneda INTO v_titular_o, v_activa_o, v_saldo_o, v_moneda_o
	FROM Cuenta WHERE id = p_id_origen;
SELECT activa, moneda INTO v_activa_d, v_moneda_d
	FROM Cuenta WHERE id = p_id_destino;

IF v_titular_o <> p_id_usuario THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RM-07: la cuenta origen no pertenece al usuario que realiza la transferencia';
END IF;
IF v_activa_o = 0 OR v_activa_d = 0 THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RM-09: la cuenta origen o destino esta inactiva';
END IF;
IF v_moneda_o <> v_moneda_d THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RM-07: las cuentas origen y destino tienen distinta moneda';
END IF;
IF p_importe > v_saldo_o THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RM-03: saldo insuficiente en la cuenta origen';
END IF;

INSERT INTO Transferencia (id_cuenta_origen, id_cuenta_destino, importe, fecha, concepto)
	VALUES (p_id_origen, p_id_destino, p_importe, p_fecha, p_concepto);
SET p_id_transferencia = LAST_INSERT_ID();


COMMIT;
END//
DELIMITER ;

DELIMITER //
CREATE PROCEDURE sp_crear_presupuesto(IN p_id_usuario INT, IN p_id_categoria INT, IN p_importe DECIMAL(12,2), IN p_mes INT, IN p_anio INT, OUT p_id_presupuesto INT)
BEGIN
DECLARE v_tipo_cat VARCHAR(10);
-- RM-13: un presupuesto por usuario, categoria, mes y ano
DECLARE EXIT HANDLER FOR 1062
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RM-13: ya existe un presupuesto para esa categoria, mes y ano';

IF p_id_categoria IS NULL OR p_importe IS NULL OR p_mes IS NULL OR p_anio IS NULL THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'faltan datos obligatorios: categoria, importe, mes o ano';
END IF;
IF NOT fn_es_cliente(p_id_usuario) THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RM-02: el propietario de un presupuesto debe ser un usuario con rol cliente';
END IF;
IF p_importe <= 0 THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RM-04: el importe debe ser mayor que 0';
END IF;
IF p_mes NOT BETWEEN 1 AND 12 THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'el mes debe estar entre 1 y 12';
END IF;

SELECT tipo INTO v_tipo_cat FROM Categoria WHERE id = p_id_categoria;
IF v_tipo_cat IS NULL THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'la categoria no existe';
END IF;
IF NOT fn_categoria_accesible(p_id_categoria, p_id_usuario) THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RM-12: la categoria es personal de otro usuario';
END IF;
IF v_tipo_cat <> 'gasto' THEN
	SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RM-14: solo se pueden presupuestar categorias de tipo gasto';
END IF;

INSERT INTO Presupuesto (id_usuario, id_categoria, importe, mes, anio, activo)
	VALUES (p_id_usuario, p_id_categoria, p_importe, p_mes, p_anio, 1);
SET p_id_presupuesto = LAST_INSERT_ID();
END//
DELIMITER ;



