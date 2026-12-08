-- ETL idempotente: ejecutar después de importar las 13 tablas CSV al esquema
-- inventory_management (DDL original del repositorio) y crear el DW.
-- Permite re-ejecución sin duplicar dimensiones/hechos. Para reflejar borrados
-- en la fuente, ejecutar primero DELETE de las tablas de hechos y recargar.
USE dw_inventario;
SET FOREIGN_KEY_CHECKS = 1;

INSERT INTO Dim_Producto
 (producto_id_origen,nombre_producto,sku,categoria_id_origen,categoria,
  proveedor_id_origen,proveedor,precio_lista,nivel_reorden,fecha_creacion)
SELECT p.product_id,p.product_name,p.sku,p.category_id,c.category_name,
       p.supplier_id,s.supplier_name,p.unit_price,p.reorder_level,p.created_at
FROM inventory_management.products p
LEFT JOIN inventory_management.categories c ON c.category_id=p.category_id
LEFT JOIN inventory_management.suppliers s ON s.supplier_id=p.supplier_id
ON DUPLICATE KEY UPDATE nombre_producto=VALUES(nombre_producto),sku=VALUES(sku),
 categoria_id_origen=VALUES(categoria_id_origen),categoria=VALUES(categoria),
 proveedor_id_origen=VALUES(proveedor_id_origen),proveedor=VALUES(proveedor),
 precio_lista=VALUES(precio_lista),nivel_reorden=VALUES(nivel_reorden),
 fecha_creacion=VALUES(fecha_creacion);

INSERT INTO Dim_Cliente
 (cliente_id_origen,nombre_cliente,correo,telefono,direccion,fecha_alta)
SELECT customer_id,customer_name,email,phone,address,created_at
FROM inventory_management.customers
ON DUPLICATE KEY UPDATE nombre_cliente=VALUES(nombre_cliente),correo=VALUES(correo),
 telefono=VALUES(telefono),direccion=VALUES(direccion),fecha_alta=VALUES(fecha_alta);

INSERT INTO Dim_Almacen (almacen_id_origen,nombre_almacen,ubicacion,telefono_contacto)
SELECT warehouse_id,warehouse_name,location,contact_number
FROM inventory_management.warehouses
ON DUPLICATE KEY UPDATE nombre_almacen=VALUES(nombre_almacen),
 ubicacion=VALUES(ubicacion),telefono_contacto=VALUES(telefono_contacto);

INSERT INTO Dim_Empleado
 (empleado_id_origen,nombre_empleado,correo,cargo,fecha_contratacion)
SELECT employee_id,employee_name,email,role,hire_date
FROM inventory_management.employees
ON DUPLICATE KEY UPDATE nombre_empleado=VALUES(nombre_empleado),correo=VALUES(correo),
 cargo=VALUES(cargo),fecha_contratacion=VALUES(fecha_contratacion);

-- Calendario continuo entre la menor y mayor fecha de pedidos/movimientos.
INSERT INTO Dim_Tiempo
 (fecha_key,fecha,anio,trimestre,mes,nombre_mes,dia,dia_semana,nombre_dia,semana_anio)
WITH RECURSIVE fechas AS (
 SELECT MIN(d) AS fecha FROM (
   SELECT DATE(order_date) d FROM inventory_management.sales_orders WHERE order_date IS NOT NULL
   UNION ALL SELECT DATE(movement_date) FROM inventory_management.stock_movements WHERE movement_date IS NOT NULL
 ) x
 UNION ALL
 SELECT DATE_ADD(fecha,INTERVAL 1 DAY) FROM fechas
 WHERE fecha < GREATEST(
   (SELECT MAX(DATE(order_date)) FROM inventory_management.sales_orders),
   (SELECT MAX(DATE(movement_date)) FROM inventory_management.stock_movements))
)
SELECT DATE_FORMAT(fecha,'%Y%m%d')+0,fecha,YEAR(fecha),QUARTER(fecha),MONTH(fecha),
       DATE_FORMAT(fecha,'%M'),DAY(fecha),DAYOFWEEK(fecha),DATE_FORMAT(fecha,'%W'),WEEK(fecha,3)
FROM fechas
WHERE fecha IS NOT NULL
ON DUPLICATE KEY UPDATE fecha=VALUES(fecha),anio=VALUES(anio),trimestre=VALUES(trimestre),
 mes=VALUES(mes),nombre_mes=VALUES(nombre_mes),dia=VALUES(dia),
 dia_semana=VALUES(dia_semana),nombre_dia=VALUES(nombre_dia),semana_anio=VALUES(semana_anio);
INSERT IGNORE INTO Dim_Tiempo(fecha_key) VALUES (0);

INSERT INTO Fact_Ventas_Productos
 (sales_item_id_origen,sales_order_id_origen,fecha_key,producto_key,cliente_key,
  almacen_key,estado_pedido,cantidad,precio_unitario,importe_linea)
SELECT i.sales_item_id,o.sales_order_id,COALESCE(DATE_FORMAT(DATE(o.order_date),'%Y%m%d')+0,0),
       dp.producto_key,dc.cliente_key,da.almacen_key,o.order_status,i.quantity,i.unit_price,
       ROUND(i.quantity*i.unit_price,2)
FROM inventory_management.sales_order_items i
JOIN inventory_management.sales_orders o ON o.sales_order_id=i.sales_order_id
JOIN Dim_Producto dp ON dp.producto_id_origen=i.product_id
JOIN Dim_Cliente dc ON dc.cliente_id_origen=o.customer_id
JOIN Dim_Almacen da ON da.almacen_id_origen=o.warehouse_id
ON DUPLICATE KEY UPDATE sales_order_id_origen=VALUES(sales_order_id_origen),
 fecha_key=VALUES(fecha_key),producto_key=VALUES(producto_key),cliente_key=VALUES(cliente_key),
 almacen_key=VALUES(almacen_key),estado_pedido=VALUES(estado_pedido),cantidad=VALUES(cantidad),
 precio_unitario=VALUES(precio_unitario),importe_linea=VALUES(importe_linea);

INSERT INTO Fact_Movimientos_Inventario
 (movement_id_origen,fecha_key,producto_key,almacen_key,empleado_key,tipo_movimiento,
  cantidad,cantidad_firmada,reference_id_origen)
SELECT m.movement_id,COALESCE(DATE_FORMAT(DATE(m.movement_date),'%Y%m%d')+0,0),
       dp.producto_key,da.almacen_key,de.empleado_key,m.movement_type,m.quantity,
       CASE LOWER(TRIM(m.movement_type))
         WHEN 'stock in' THEN m.quantity WHEN 'in' THEN m.quantity
         WHEN 'stock out' THEN -m.quantity WHEN 'out' THEN -m.quantity
         ELSE NULL END,
       m.reference_id
FROM inventory_management.stock_movements m
JOIN Dim_Producto dp ON dp.producto_id_origen=m.product_id
JOIN Dim_Almacen da ON da.almacen_id_origen=m.warehouse_id
LEFT JOIN Dim_Empleado de ON de.empleado_id_origen=m.employee_id
ON DUPLICATE KEY UPDATE fecha_key=VALUES(fecha_key),producto_key=VALUES(producto_key),
 almacen_key=VALUES(almacen_key),empleado_key=VALUES(empleado_key),
 tipo_movimiento=VALUES(tipo_movimiento),cantidad=VALUES(cantidad),
 cantidad_firmada=VALUES(cantidad_firmada),reference_id_origen=VALUES(reference_id_origen);

INSERT INTO Fact_Existencia_Actual
 (inventory_id_origen,producto_key,almacen_key,fecha_actualizacion,cantidad_disponible,valor_estimado)
SELECT wi.inventory_id,dp.producto_key,da.almacen_key,wi.last_updated,wi.quantity_available,
       ROUND(wi.quantity_available*dp.precio_lista,2)
FROM inventory_management.warehouse_inventory wi
JOIN Dim_Producto dp ON dp.producto_id_origen=wi.product_id
JOIN Dim_Almacen da ON da.almacen_id_origen=wi.warehouse_id
ON DUPLICATE KEY UPDATE producto_key=VALUES(producto_key),almacen_key=VALUES(almacen_key),
 fecha_actualizacion=VALUES(fecha_actualizacion),cantidad_disponible=VALUES(cantidad_disponible),
 valor_estimado=VALUES(valor_estimado);

-- Reconciliación ETL: esperado vs cargado (cada pareja debe coincidir).
SELECT 'ventas_linea' objeto,
 (SELECT COUNT(*) FROM inventory_management.sales_order_items) filas_fuente,
 (SELECT COUNT(*) FROM Fact_Ventas_Productos) filas_dw
UNION ALL SELECT 'movimientos',
 (SELECT COUNT(*) FROM inventory_management.stock_movements),
 (SELECT COUNT(*) FROM Fact_Movimientos_Inventario)
UNION ALL SELECT 'existencias',
 (SELECT COUNT(*) FROM inventory_management.warehouse_inventory),
 (SELECT COUNT(*) FROM Fact_Existencia_Actual);
