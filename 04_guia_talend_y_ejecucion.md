# Guía de ejecución: ETL en Talend y MySQL

## Qué se construyó

El ZIP contiene datos sintéticos de inventario y ventas. El repositorio llama al proyecto **Inventory Management System**; no contiene datos de eventos. El diseño conserva las cinco dimensiones acordadas, el hecho de líneas de venta y el hecho de movimientos. Se agrega `Fact_Existencia_Actual` porque el archivo `warehouse_inventory.csv` es una instantánea de cantidades, no un movimiento histórico.

## Archivos y orden

1. `00_esquema_fuente.sql`: crea las 13 tablas fuente vacías.
2. Importar los 13 CSV mediante `J01_CARGA_STAGING` en Talend.
3. `01_dw_inventario_schema.sql`: crea dimensiones y hechos del datamart.
4. `02_etl_carga_dw.sql`: carga dimensiones y hechos desde `inventory_management`.
5. `03_exploracion_inventario.sql`: análisis y consultas de comprobación.

Los SQL se ejecutan en MySQL Workbench conectado al mismo servidor que Talend. Ejecutar cada archivo por completo, en el orden anterior. El ETL carga estados de venta sin excluirlos; al interpretar ventas completadas, los análisis filtran `Completed`.

## Salida ETL ya generada y verificada

También se incluyen los ocho CSV de dimensiones/hechos en `datos_warehouse/` y los CSV de resultados de exploración. El 8 de diciembre de 2026 volví a ejecutar el proceso sobre los 13 archivos del ZIP y concilié las filas generadas: 150 productos, 400 clientes, 501 días calendario más la fila de fecha desconocida, 6 almacenes, 25 empleados, 1.500 líneas de venta, 1.200 movimientos y 900 saldos. Los totales monetarios se redondean a dos decimales. Para cargar esta salida en una instalación nueva, crea el esquema con `01_dw_inventario_schema.sql` y carga primero los cinco CSV `Dim_*.csv`, luego los tres `Fact_*.csv` en sus tablas homónimas. El archivo `08_carga_csv_transformados_dw.sql` contiene inserciones directas equivalentes. En Talend usa un subjob `tFileInputDelimited` → `tMysqlOutput` por archivo, con encabezado activado, separador coma y `Insert`; conserva las claves que ya están en los CSV. Respeta ese orden para que las claves foráneas estén disponibles.

Si quieres reproducir la transformación desde los 13 CSV originales, ejecuta el archivo `07_ejecutar_etl_exploracion.ps1` indicando la carpeta fuente y una carpeta de salida. Ese script genera las dimensiones, hechos, resultados de exploración y un archivo de reconciliación. El SQL `02_etl_carga_dw.sql` es la alternativa cuando los CSV fuente ya están cargados en `inventory_management`.

## Job J01_CARGA_STAGING (CSV → esquema fuente)

Ejecuta primero `00_esquema_fuente.sql`. En Talend, crea una conexión MySQL a la base `inventory_management` y configura un subjob por archivo. Cada subjob usa `tFileInputDelimited` → `tMysqlOutput`; el esquema de cada componente de entrada debe coincidir con las columnas CSV en este orden:

| Archivo | Tabla destino | Orden de columnas |
|---|---|---|
| categories.csv | categories | category_id, category_name, description |
| suppliers.csv | suppliers | supplier_id, supplier_name, email, phone, address, created_at |
| warehouses.csv | warehouses | warehouse_id, warehouse_name, location, contact_number |
| customers.csv | customers | customer_id, customer_name, email, phone, address, created_at |
| employees.csv | employees | employee_id, employee_name, email, role, hire_date |
| products.csv | products | product_id, product_name, category_id, supplier_id, unit_price, reorder_level, sku, created_at |
| warehouse_inventory.csv | warehouse_inventory | inventory_id, warehouse_id, product_id, quantity_available, last_updated |
| purchase_orders.csv | purchase_orders | purchase_order_id, supplier_id, warehouse_id, order_date, expected_date, status |
| purchase_order_items.csv | purchase_order_items | purchase_item_id, purchase_order_id, product_id, quantity, unit_cost |
| sales_orders.csv | sales_orders | sales_order_id, customer_id, warehouse_id, order_date, order_status |
| sales_order_items.csv | sales_order_items | sales_item_id, sales_order_id, product_id, quantity, unit_price |
| payments.csv | payments | payment_id, sales_order_id, payment_date, amount, payment_method, payment_status |
| stock_movements.csv | stock_movements | movement_id, product_id, warehouse_id, employee_id, movement_type, quantity, movement_date, reference_id |

En `tFileInputDelimited`: separador coma, primera fila como encabezado, codificación UTF-8 y comillas dobles como calificador de texto. En `tMysqlOutput`: tabla existente, acción `Insert`, sin truncar. No mapear las columnas por posición a ciegas: confirma los nombres del esquema en el editor de metadatos. Ejecuta los subjobs en el orden de la tabla para respetar claves foráneas. Para repetir una carga inicial, vacía las tablas dependientes primero o usa una base limpia.

## Job J02_CARGA_DATAMART (transformar y cargar)

La transformación está expresada en `02_etl_carga_dw.sql`, para que la carga sea reproducible y verificable en Workbench. Puedes documentar el Job Talend con una conexión `tMysqlConnection`, componentes `tMysqlRow` secuenciados con `OnSubjobOk` para las fases Dim_Producto, Dim_Cliente, Dim_Almacen, Dim_Empleado, Dim_Tiempo, Fact_Ventas_Productos, Fact_Movimientos_Inventario y Fact_Existencia_Actual, y un último `tMysqlInput` para la reconciliación de filas. Copia a cada `tMysqlRow` la sentencia `INSERT` de esa fase del SQL ETL.

La conexión y las credenciales dependen de la instalación local, así que no están incluidas. El Job nativo `J02_ETL_EXPLORACION_CSV` ya quedó guardado y se ejecutó desde Talend: el componente `tJava_1` invoca el proceso reproducible de PowerShell, que transforma los 13 CSV y vuelve a producir la exploración. Talend informó `Exit code = 0`; la salida confirmó 5.795 filas y la reconciliación resultó verdadera en las ocho tablas. El componente ejecuta el script externo; la lógica de transformación está documentada en `07_ejecutar_etl_exploracion.ps1`. `J01_CARGA_STAGING` sigue siendo un borrador sin guardar ni ejecutar. La carga de MySQL previamente realizada se documenta en `09_resultado_mysql_local.md`; no se recargó durante esta corrida.

El archivo nativo del Job se incluye en `talend_job/`. El código del componente usa las rutas locales del proyecto Codex actual. Si se extrae esta entrega en otra carpeta, actualiza `RUTA_SCRIPT`, `RUTA_FUENTE` y `RUTA_SALIDA` en el código de `tJava_1` antes de ejecutarlo.

## Decisiones de modelado

- `Fact_Ventas_Productos`: grano de una línea en `sales_order_items`; el importe es `quantity × unit_price`.
- `Fact_Movimientos_Inventario`: grano de un registro en `stock_movements`. `Stock In` suma, `Stock Out` resta; `Adjustment` mantiene cantidad absoluta y signo desconocido (`NULL`).
- `Fact_Existencia_Actual`: instantánea por producto/almacén; valor = cantidad disponible × precio de lista. Es una estimación, no una valoración contable.
- `payments` queda fuera de los hechos acordados. Se puede agregar después un hecho de pagos a grano `payment_id` si el profesor lo requiere.
- La tabla fuente usa fechas con hora en `sales_orders.order_date` aunque el DDL declara `DATE`; la dimensión trunca a día para obtener la clave YYYYMMDD.
