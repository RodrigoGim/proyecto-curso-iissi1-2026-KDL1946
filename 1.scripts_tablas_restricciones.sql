CREATE TABLE Usuario (
	id INT PRIMARY KEY AUTO_INCREMENT,
	nombre VARCHAR(255) UNIQUE NOT NULL,
	contraseña VARCHAR(255),
	email VARCHAR(255) UNIQUE NOT NULL,
	fecha_alta DATE NOT NULL,
	rol VARCHAR(255),
	CONSTRAINT rol_valido CHECK(rol IN ('cliente','administrador'))
);

CREATE TABLE Cuenta (
	id INT PRIMARY KEY AUTO_INCREMENT,
	usuarioid INT NOT NULL,
	nombre VARCHAR(255) NOT NULL,
	saldo DECIMAL(10,2) NOT NULL,
	fecha_apertura DATE NOT NULL DEFAULT CURDATE(),
	activa TINYINT(1) DEFAULT 1,
	moneda VARCHAR(3) DEFAULT 'EUR',
	tipo VARCHAR(255) NOT NULL
	CONSTRAINT tipo CHECK(tipo IN('corriente','efectivo','tarjeta','ahorro')),
	FOREIGN KEY (usuarioid) REFERENCES Usuario(id)
		ON DELETE CASCADE
		ON UPDATE CASCADE
);

CREATE TABLE Categoria(
	id INT PRIMARY KEY AUTO_INCREMENT,
	id_usuario INT NULL,
	nombre VARCHAR(255) NOT NULL,
	tipo VARCHAR(255) NOT NULL,
	ambito VARCHAR(255) NOT NULL,
	CONSTRAINT tipo CHECK(tipo IN ('ingreso','gasto')),
	CONSTRAINT ambito CHECK(ambito IN ('personal','general')),
	CONSTRAINT categoria_valida CHECK ((ambito = 'general'  AND id_usuario IS NULL) OR (ambito = 'personal' AND id_usuario IS NOT NULL)),
	FOREIGN KEY (id_usuario) REFERENCES Usuario(id)
		ON DELETE RESTRICT
		ON UPDATE RESTRICT
);

CREATE TABLE Movimiento(
	id INT PRIMARY KEY AUTO_INCREMENT,
	id_categoria INT NOT NULL,
	id_cuenta INT NOT NULL,
	importe DECIMAL(10,2) NOT NULL,
	fecha_registro DATE NOT NULL,
	descripcion VARCHAR(255),
	metodo_pago VARCHAR(255),
	tipo VARCHAR(255),
	fecha_movimiento DATE NOT NULL,
	CONSTRAINT metodo_pago_valido CHECK(metodo_pago IN ('efectivo','tarjeta','Bizum','transferencia','domiciliacion')),
	CONSTRAINT tipo_valido CHECK(tipo IN ('ingreso','gasto')),
	CONSTRAINT importe_valido CHECK(importe > 0),
	FOREIGN KEY (id_categoria) REFERENCES categoria(id),
	FOREIGN KEY (id_cuenta) REFERENCES cuenta(id)
);

CREATE TABLE Transferencia(
	id_transferencia INT PRIMARY KEY AUTO_INCREMENT,
   importe DECIMAL(10,2) NOT NULL,
   fecha DATE NOT NULL,
   concepto  VARCHAR(255) DEFAULT NULL,
   id_cuenta_origen  INT NOT NULL,
   id_cuenta_destino INT NOT NULL,
   CONSTRAINT cuentas_validas CHECK(id_cuenta_origen <> id_cuenta_destino),
   CONSTRAINT importe_valido CHECK(importe > 0),
   FOREIGN KEY (id_cuenta_origen) REFERENCES usuario(id),
   FOREIGN KEY (id_cuenta_destino) REFERENCES usuario(id)
);

CREATE TABLE Presupuesto(
	id INT PRIMARY KEY AUTO_INCREMENT,
	id_categoria INT NOT NULL,
	id_usuario INT NOT NULL,
	importe DECIMAL(10,2) NOT NULL,
	mes TINYINT(2) NOT NULL,
	anio TINYINT(4) NOT NULL,
	activo TINYINT(1) NOT NULL DEFAULT 1,
	CONSTRAINT importe_valido CHECK(importe > 0),
	CONSTRAINT mes_valido CHECK(mes BETWEEN 1 AND 12),
	FOREIGN KEY (id_categoria) REFERENCES categoria(id)
		ON DELETE CASCADE
		ON UPDATE CASCADE,
	FOREIGN KEY (id_usuario) REFERENCES usuario(id)
		ON DELETE CASCADE
		ON UPDATE CASCADE
);


