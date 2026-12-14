INSERT INTO Usuario (`id`, `nombre`, `contraseña`, `email`, `fecha_alta`, `rol`) VALUES
	(1, 'Admin Sistema', '04445e6487736590d1ef50186b414e737e0164683cbbec64e00e73c000fd3bef', 'admin@finanzas.com', '2026-01-10', 'administrador'),
	(2, 'Ana García', 'd0e535823416aeaa94be9c9af28eb4e80298e87ec1522e1d431e2915457bdde0', 'ana@correo.com', '2026-06-15', 'cliente'),
	(3, 'Luis Pérez', 'c45b99690df2960478649c4a01203685ca3813785cf192b69596730595a3be76', 'luis@correo.com', '2026-09-10', 'cliente'),
	(4, 'Marta López', '8879cffcbd84f01c9963edaed8c097ae416ee17dbb89f06b31c25e6838df9d90', 'marta@correo.com', '2026-09-18', 'cliente');

INSERT INTO Categoria (`id`, `id_usuario`, `nombre`, `tipo`, `ambito`) VALUES
	(1, NULL, 'Otros gastos', 'gasto', 'general'),
	(2, NULL, 'Otros ingresos', 'ingreso', 'general'),
	(3, NULL, 'Alimentación', 'gasto', 'general'),
	(4, NULL, 'Transporte', 'gasto', 'general'),
	(5, NULL, 'Ocio', 'gasto', 'general'),
	(6, NULL, 'Vivienda', 'gasto', 'general'),
	(7, NULL, 'Salud', 'gasto', 'general'),
	(8, NULL, 'Nómina', 'ingreso', 'general'),
	(9, 2, 'Mascota', 'gasto', 'personal'),
	(10, 2, 'Freelance', 'ingreso', 'personal'),
	(11, 3, 'Gimnasio', 'gasto', 'personal'),
	(12, 3, 'Mascota', 'gasto', 'personal'),
	(13, 4, 'Viajes', 'gasto', 'personal');

INSERT INTO Cuenta (`id`, `nombre`, `tipo`, `saldo`, `fecha_apertura`, `activa`, `moneda`, `id_usuario`) VALUES
	(1, 'Cuenta nómina', 'corriente', 7087.95, '2026-06-20', 1, 'EUR', 2),
	(2, 'Hucha', 'ahorro', 1400.00, '2026-07-01', 1, 'EUR', 2),
	(3, 'Efectivo', 'efectivo', 102.80, '2026-11-01', 1, 'EUR', 2),
	(4, 'Cuenta corriente', 'corriente', 3799.40, '2026-09-15', 1, 'EUR', 3),
	(5, 'Tarjeta prepago', 'tarjeta', 60.00, '2026-11-01', 1, 'EUR', 3),
	(6, 'Cuenta principal', 'corriente', 3372.60, '2026-09-20', 1, 'EUR', 4),
	(7, 'Cuenta USD', 'corriente', 179.50, '2026-11-01', 1, 'USD', 4),
	(8, 'Cuenta antigua', 'corriente', 0.00, '2025-01-10', 0, 'EUR', 2);

INSERT INTO Movimiento (`id`, `id_categoria`, `id_cuenta`, `tipo`, `importe`, `fecha_registro`, `fecha_movimiento`, `descripcion`, `metodo_pago`) VALUES
	(1, 8, 1, 'ingreso', 1800.00, '2026-07-01', '2026-07-01', 'Nómina julio', 'transferencia'),
	(2, 2, 2, 'ingreso', 1000.00, '2026-07-05', '2026-07-05', 'Ingreso inicial de la hucha', 'transferencia'),
	(3, 3, 1, 'gasto', 215.40, '2026-07-09', '2026-07-09', 'Compra mensual supermercado', 'tarjeta'),
	(4, 8, 1, 'ingreso', 1800.00, '2026-08-01', '2026-08-01', 'Nómina agosto', 'transferencia'),
	(5, 3, 1, 'gasto', 198.75, '2026-08-09', '2026-08-09', 'Compra mensual supermercado', 'tarjeta'),
	(6, 8, 1, 'ingreso', 1800.00, '2026-09-01', '2026-09-01', 'Nómina septiembre', 'transferencia'),
	(7, 3, 1, 'gasto', 230.10, '2026-09-09', '2026-09-09', 'Compra mensual supermercado', 'tarjeta'),
	(8, 8, 1, 'ingreso', 1800.00, '2026-10-01', '2026-10-01', 'Nómina octubre', 'transferencia'),
	(9, 8, 4, 'ingreso', 1500.00, '2026-10-01', '2026-10-01', 'Nómina octubre', 'transferencia'),
	(10, 8, 6, 'ingreso', 2100.00, '2026-10-01', '2026-10-01', 'Nómina octubre', 'transferencia'),
	(11, 6, 6, 'gasto', 800.00, '2026-10-02', '2026-10-02', 'Alquiler octubre', 'domiciliacion'),
	(12, 6, 1, 'gasto', 650.00, '2026-10-03', '2026-10-03', 'Alquiler octubre', 'domiciliacion'),
	(13, 3, 4, 'gasto', 180.20, '2026-10-08', '2026-10-08', 'Compra mensual supermercado', 'tarjeta'),
	(14, 3, 1, 'gasto', 205.00, '2026-10-09', '2026-10-09', 'Compra mensual supermercado', 'tarjeta'),
	(15, 3, 6, 'gasto', 250.00, '2026-10-10', '2026-10-10', 'Supermercado', 'tarjeta'),
	(16, 8, 1, 'ingreso', 1800.00, '2026-11-01', '2026-11-01', 'Nómina noviembre', 'transferencia'),
	(17, 8, 4, 'ingreso', 1500.00, '2026-11-01', '2026-11-01', 'Nómina noviembre', 'transferencia'),
	(18, 8, 6, 'ingreso', 2100.00, '2026-11-01', '2026-11-01', 'Nómina noviembre', 'transferencia'),
	(19, 6, 6, 'gasto', 800.00, '2026-11-02', '2026-11-02', 'Alquiler noviembre', 'domiciliacion'),
	(20, 6, 1, 'gasto', 650.00, '2026-11-03', '2026-11-03', 'Alquiler noviembre', 'domiciliacion');

INSERT INTO `Transferencia` (`id`, `id_cuenta_origen`, `id_cuenta_destino`, `importe`, `fecha`, `concepto`) VALUES
	(1, 1, 3, 150.00, '2026-11-02', 'Retirada para efectivo'),
	(2, 4, 5, 100.00, '2026-11-03', 'Recarga tarjeta'),
	(3, 1, 2, 200.00, '2026-11-05', 'Ahorro mensual'),
	(4, 4, 1, 50.00, '2026-11-22', 'Devolución cena'),
	(5, 1, 6, 120.00, '2026-12-01', 'Regalo cumpleaños'),
	(6, 1, 2, 200.00, '2026-12-05', NULL);

INSERT INTO `Presupuesto` (`id`, `id_usuario`, `id_categoria`, `importe`, `mes`, `anio`, `activo`) VALUES
	(1, 2, 3, 250.00, 11, 2026, 1),
	(2, 2, 3, 250.00, 12, 2026, 1),
	(3, 2, 5, 100.00, 11, 2026, 1),
	(4, 2, 5, 100.00, 12, 2026, 1),
	(5, 2, 9, 60.00, 11, 2026, 1),
	(6, 2, 6, 700.00, 11, 2026, 1),
	(7, 2, 4, 50.00, 10, 2026, 0),
	(8, 3, 3, 200.00, 11, 2026, 1),
	(9, 3, 11, 30.00, 11, 2026, 1),
	(10, 4, 3, 300.00, 11, 2026, 1);
