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

