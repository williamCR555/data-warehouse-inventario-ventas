# Cierre de hitos 3 y 4: ETL y exploración

## Hito 3 — Diseño y desarrollo de procesos ETL

El flujo reproducible toma los 13 CSV originales del conjunto `inventory_management_datasets`, construye cinco dimensiones (`Dim_Producto`, `Dim_Cliente`, `Dim_Tiempo`, `Dim_Almacen`, `Dim_Empleado`), genera los hechos de ventas y movimientos, y conserva el saldo de inventario actual en `Fact_Existencia_Actual`. La transformación se implementa en `07_ejecutar_etl_exploracion.ps1`; el equivalente para cargar desde las tablas relacionales está en `02_etl_carga_dw.sql`.

La prueba del 8 de diciembre de 2026 procesó 5.795 filas en 13 archivos. La conciliación generó exactamente las cantidades esperadas: 150 productos, 400 clientes, 502 fechas (incluida la clave desconocida), 6 almacenes, 25 empleados, 1.500 líneas de venta, 1.200 movimientos y 900 saldos. Todas las filas concilian. El ETL conserva `Adjustment` sin signo inferido y redondea los importes a dos decimales.

## Hito 4 — Herramienta y exploración

`06_panel_exploracion.html` es el tablero que se puede abrir en cualquier navegador, sin instalar herramientas. `03_exploracion_inventario.sql` contiene consultas reproducibles para estado de pedido, ventas completadas por mes, productos y clientes principales, alertas de reorden, saldos por almacén/categoría, movimientos por tipo y actividad por empleado. Las tablas CSV de resultados están en `datos_warehouse/` y el resumen interpretativo en `05_resultados_exploracion.md`.

Resultados clave del conjunto sintético: 8.851.536,12 de importe en pedidos `Completed`; 66.346 unidades disponibles; 221.131.704,72 de valor estimado a precio de lista; 1.200 movimientos, 400 por tipo. El dataset no informa moneda. El valor del inventario es una estimación operacional y los ajustes carecen de sentido explícito.

## Ejecución reproducible

1. Extraer el ZIP original y ubicar la carpeta `inventory_management_datasets`.
2. Ejecutar PowerShell:

   `& .\07_ejecutar_etl_exploracion.ps1 -SourcePath "RUTA\inventory_management_datasets" -OutputPath "RUTA\salida_dw"`

3. Confirmar que `reconciliacion_etl.csv` tenga `coincide=True` en sus ocho filas.
4. Abrir `salida_dw\exploracion_indicadores.csv` o el tablero `06_panel_exploracion.html`.
5. Para cargar en MySQL, crear el esquema con `01_dw_inventario_schema.sql` y cargar primero dimensiones y luego hechos desde `salida_dw`. También se puede usar la ruta SQL `00_esquema_fuente.sql` → cargar CSV originales a tablas fuente → `01_dw_inventario_schema.sql` → `02_etl_carga_dw.sql` → `03_exploracion_inventario.sql`.

## Estado transparente de herramientas

La transformación y la exploración se ejecutaron desde el Job nativo `J02_ETL_EXPLORACION_CSV` en Talend. Su componente `tJava_1` invoca el script reproducible de PowerShell; Talend cerró con `Exit code = 0`, confirmó 5.795 filas procesadas y las ocho tablas conciliaron. La lógica ETL está en el script incluido. La carga previa de MySQL está descrita en `09_resultado_mysql_local.md`; esta corrida no volvió a cargar MySQL. `J01_CARGA_STAGING` sigue como borrador. El Job J02 usa las rutas de esta carpeta local; si se extrae el ZIP en otra ubicación, ajusta las tres rutas de su componente antes de ejecutarlo.

## Título y fuente

El proyecto se presenta como **Data Warehouse para Gestión de Inventario y Ventas**, de acuerdo con los productos, clientes, almacenes, compras, ventas y movimientos incluidos en el dataset sintético del repositorio [Hariharans1971/inventory-management-system](https://github.com/Hariharans1971/inventory-management-system).
