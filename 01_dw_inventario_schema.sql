-- Data warehouse para el dataset público Inventory Management System.
-- MySQL 8.0+. Ejecutar una vez. No modifica la base fuente inventory_management.
CREATE DATABASE IF NOT EXISTS dw_inventario
  CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE dw_inventario;

CREATE TABLE IF NOT EXISTS Dim_Producto (
  producto_key BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  producto_id_origen INT NOT NULL,
  nombre_producto VARCHAR(150) NOT NULL,
  sku VARCHAR(50),
  categoria_id_origen INT,
  categoria VARCHAR(100),
  proveedor_id_origen INT,
  proveedor VARCHAR(150),
  precio_lista DECIMAL(10,2) NOT NULL,
  nivel_reorden INT,
  fecha_creacion DATETIME,
  PRIMARY KEY (producto_key), UNIQUE KEY uq_producto_origen (producto_id_origen)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS Dim_Cliente (
  cliente_key BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  cliente_id_origen INT NOT NULL,
  nombre_cliente VARCHAR(150) NOT NULL,
  correo VARCHAR(150), telefono VARCHAR(20), direccion TEXT,
  fecha_alta DATETIME,
  PRIMARY KEY (cliente_key), UNIQUE KEY uq_cliente_origen (cliente_id_origen)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS Dim_Tiempo (
  fecha_key INT NOT NULL COMMENT 'YYYYMMDD; 0 = fecha no informada',
  fecha DATE,
  anio SMALLINT, trimestre TINYINT, mes TINYINT, nombre_mes VARCHAR(12),
  dia TINYINT, dia_semana TINYINT, nombre_dia VARCHAR(12), semana_anio TINYINT,
  PRIMARY KEY (fecha_key)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS Dim_Almacen (
  almacen_key BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  almacen_id_origen INT NOT NULL,
  nombre_almacen VARCHAR(150) NOT NULL,
  ubicacion VARCHAR(255), telefono_contacto VARCHAR(20),
  PRIMARY KEY (almacen_key), UNIQUE KEY uq_almacen_origen (almacen_id_origen)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS Dim_Empleado (
  empleado_key BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  empleado_id_origen INT NOT NULL,
  nombre_empleado VARCHAR(150) NOT NULL,
  correo VARCHAR(150), cargo VARCHAR(100), fecha_contratacion DATE,
  PRIMARY KEY (empleado_key), UNIQUE KEY uq_empleado_origen (empleado_id_origen)
) ENGINE=InnoDB;

-- Grano: una fila por sales_order_items.sales_item_id.
CREATE TABLE IF NOT EXISTS Fact_Ventas_Productos (
  venta_key BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  sales_item_id_origen INT NOT NULL,
  sales_order_id_origen INT NOT NULL,
  fecha_key INT NOT NULL,
  producto_key BIGINT UNSIGNED NOT NULL,
  cliente_key BIGINT UNSIGNED NOT NULL,
  almacen_key BIGINT UNSIGNED NOT NULL,
  estado_pedido VARCHAR(50),
  cantidad INT NOT NULL,
  precio_unitario DECIMAL(10,2) NOT NULL,
  importe_linea DECIMAL(14,2) NOT NULL,
  PRIMARY KEY (venta_key), UNIQUE KEY uq_venta_linea_origen (sales_item_id_origen),
  KEY ix_ventas_fecha_producto (fecha_key, producto_key),
  KEY ix_ventas_cliente (cliente_key), KEY ix_ventas_almacen (almacen_key),
  CONSTRAINT fk_vta_tiempo FOREIGN KEY (fecha_key) REFERENCES Dim_Tiempo(fecha_key),
  CONSTRAINT fk_vta_producto FOREIGN KEY (producto_key) REFERENCES Dim_Producto(producto_key),
  CONSTRAINT fk_vta_cliente FOREIGN KEY (cliente_key) REFERENCES Dim_Cliente(cliente_key),
  CONSTRAINT fk_vta_almacen FOREIGN KEY (almacen_key) REFERENCES Dim_Almacen(almacen_key)
) ENGINE=InnoDB;

-- Grano: una fila por stock_movements.movement_id.
-- Para Adjustment no se inventa signo: cantidad_firmada queda NULL.
CREATE TABLE IF NOT EXISTS Fact_Movimientos_Inventario (
  movimiento_key BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  movement_id_origen INT NOT NULL,
  fecha_key INT NOT NULL,
  producto_key BIGINT UNSIGNED NOT NULL,
  almacen_key BIGINT UNSIGNED NOT NULL,
  empleado_key BIGINT UNSIGNED,
  tipo_movimiento VARCHAR(50),
  cantidad INT NOT NULL,
  cantidad_firmada INT,
  reference_id_origen INT,
  PRIMARY KEY (movimiento_key), UNIQUE KEY uq_mov_origen (movement_id_origen),
  KEY ix_mov_fecha_producto (fecha_key, producto_key),
  KEY ix_mov_almacen (almacen_key),
  CONSTRAINT fk_mov_tiempo FOREIGN KEY (fecha_key) REFERENCES Dim_Tiempo(fecha_key),
  CONSTRAINT fk_mov_producto FOREIGN KEY (producto_key) REFERENCES Dim_Producto(producto_key),
  CONSTRAINT fk_mov_almacen FOREIGN KEY (almacen_key) REFERENCES Dim_Almacen(almacen_key),
  CONSTRAINT fk_mov_empleado FOREIGN KEY (empleado_key) REFERENCES Dim_Empleado(empleado_key)
) ENGINE=InnoDB;

-- Se conserva la instantánea operativa de existencias en una tabla separada:
-- warehouse_inventory no es un movimiento y no debe mezclarse con el ledger.
CREATE TABLE IF NOT EXISTS Fact_Existencia_Actual (
  inventory_id_origen INT NOT NULL,
  producto_key BIGINT UNSIGNED NOT NULL,
  almacen_key BIGINT UNSIGNED NOT NULL,
  fecha_actualizacion DATETIME,
  cantidad_disponible INT NOT NULL,
  valor_estimado DECIMAL(16,2) NOT NULL,
  PRIMARY KEY (inventory_id_origen),
  CONSTRAINT fk_stock_producto FOREIGN KEY (producto_key) REFERENCES Dim_Producto(producto_key),
  CONSTRAINT fk_stock_almacen FOREIGN KEY (almacen_key) REFERENCES Dim_Almacen(almacen_key)
) ENGINE=InnoDB;
