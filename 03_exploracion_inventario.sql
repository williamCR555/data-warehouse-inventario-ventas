-- Consultas de exploración para MySQL 8.0+. Ejecutar después del ETL.
USE dw_inventario;

-- 1. Volumen cargado y cobertura temporal.
SELECT 'productos' tabla,COUNT(*) filas FROM Dim_Producto
UNION ALL SELECT 'clientes',COUNT(*) FROM Dim_Cliente
UNION ALL SELECT 'almacenes',COUNT(*) FROM Dim_Almacen
UNION ALL SELECT 'empleados',COUNT(*) FROM Dim_Empleado
UNION ALL SELECT 'lineas_venta',COUNT(*) FROM Fact_Ventas_Productos
UNION ALL SELECT 'movimientos',COUNT(*) FROM Fact_Movimientos_Inventario
UNION ALL SELECT 'existencias',COUNT(*) FROM Fact_Existencia_Actual;
SELECT MIN(fecha) desde,MAX(fecha) hasta,COUNT(*) dias_calendario FROM Dim_Tiempo WHERE fecha IS NOT NULL;

-- 2. Ventas por estado: los importes incluyen todos los estados.
SELECT estado_pedido,COUNT(DISTINCT sales_order_id_origen) pedidos,
       SUM(cantidad) unidades,ROUND(SUM(importe_linea),2) importe
FROM Fact_Ventas_Productos GROUP BY estado_pedido ORDER BY importe DESC;

-- 3. Serie mensual de ventas completadas (métrica de ventas finalizadas).
SELECT t.anio,t.mes,t.nombre_mes,COUNT(DISTINCT f.sales_order_id_origen) pedidos,
       SUM(f.cantidad) unidades,ROUND(SUM(f.importe_linea),2) importe_completado
FROM Fact_Ventas_Productos f JOIN Dim_Tiempo t ON t.fecha_key=f.fecha_key
WHERE LOWER(TRIM(f.estado_pedido))='completed'
GROUP BY t.anio,t.mes,t.nombre_mes ORDER BY t.anio,t.mes;

-- 4. Productos más vendidos por importe completado.
SELECT p.producto_id_origen,p.nombre_producto,p.categoria,
       SUM(f.cantidad) unidades,ROUND(SUM(f.importe_linea),2) importe_completado
FROM Fact_Ventas_Productos f JOIN Dim_Producto p USING(producto_key)
WHERE LOWER(TRIM(f.estado_pedido))='completed'
GROUP BY p.producto_id_origen,p.nombre_producto,p.categoria
ORDER BY importe_completado DESC LIMIT 15;

-- 5. Clientes principales por ventas completadas.
SELECT c.cliente_id_origen,c.nombre_cliente,COUNT(DISTINCT f.sales_order_id_origen) pedidos,
       ROUND(SUM(f.importe_linea),2) importe_completado
FROM Fact_Ventas_Productos f JOIN Dim_Cliente c USING(cliente_key)
WHERE LOWER(TRIM(f.estado_pedido))='completed'
GROUP BY c.cliente_id_origen,c.nombre_cliente ORDER BY importe_completado DESC LIMIT 15;

-- 6. Estado de reorden usando inventario actual y umbral del producto.
SELECT p.producto_id_origen,p.nombre_producto,a.nombre_almacen,
       e.cantidad_disponible,p.nivel_reorden,
       CASE WHEN e.cantidad_disponible=0 THEN 'Sin existencias'
            WHEN e.cantidad_disponible<=p.nivel_reorden THEN 'Reponer'
            ELSE 'Disponible' END alerta,
       e.valor_estimado
FROM Fact_Existencia_Actual e JOIN Dim_Producto p USING(producto_key)
JOIN Dim_Almacen a USING(almacen_key)
WHERE e.cantidad_disponible<=p.nivel_reorden
ORDER BY e.cantidad_disponible,p.nombre_producto;

-- 7. Valor estimado de existencias por almacén/categoría.
SELECT a.nombre_almacen,p.categoria,SUM(e.cantidad_disponible) unidades,
       ROUND(SUM(e.valor_estimado),2) valor_estimado
FROM Fact_Existencia_Actual e JOIN Dim_Producto p USING(producto_key)
JOIN Dim_Almacen a USING(almacen_key)
GROUP BY a.nombre_almacen,p.categoria ORDER BY valor_estimado DESC;

-- 8. Movimientos por tipo; Adjustment carece de signo explícito en el origen.
SELECT tipo_movimiento,COUNT(*) movimientos,SUM(cantidad) unidades,
       SUM(cantidad_firmada) unidades_firmadas
FROM Fact_Movimientos_Inventario GROUP BY tipo_movimiento ORDER BY tipo_movimiento;

-- 9. Actividad de movimientos por empleado.
SELECT COALESCE(e.nombre_empleado,'Sin empleado asignado') empleado,
       COUNT(*) movimientos,SUM(m.cantidad) unidades
FROM Fact_Movimientos_Inventario m LEFT JOIN Dim_Empleado e USING(empleado_key)
GROUP BY e.nombre_empleado ORDER BY movimientos DESC;

-- 10. Comprobación de claves de origen sin dimensión (debe devolver cero filas).
SELECT 'producto' caso,COUNT(*) faltantes FROM Fact_Ventas_Productos f
LEFT JOIN Dim_Producto d USING(producto_key) WHERE d.producto_key IS NULL
UNION ALL SELECT 'cliente',COUNT(*) FROM Fact_Ventas_Productos f
LEFT JOIN Dim_Cliente d USING(cliente_key) WHERE d.cliente_key IS NULL
UNION ALL SELECT 'almacen_movimiento',COUNT(*) FROM Fact_Movimientos_Inventario f
LEFT JOIN Dim_Almacen d USING(almacen_key) WHERE d.almacen_key IS NULL;
