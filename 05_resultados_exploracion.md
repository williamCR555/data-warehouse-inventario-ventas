# Data Warehouse para Gestión de Inventario y Ventas: exploración de datos

## Alcance y fuente

Se analizó el ZIP público `inventory_management_2000plus_datasets.zip` del repositorio [Hariharans1971/inventory-management-system](https://github.com/Hariharans1971/inventory-management-system). El propio repositorio describe los datos como sintéticos y educativos. Por tanto, los resultados ilustran el método y no representan una empresa real.

## Perfil de los archivos

| Tabla CSV | Filas |
|---|---:|
| categories | 8 |
| suppliers | 20 |
| products | 150 |
| warehouses | 6 |
| warehouse_inventory | 900 |
| purchase_orders | 120 |
| purchase_order_items | 466 |
| customers | 400 |
| sales_orders | 500 |
| sales_order_items | 1.500 |
| payments | 500 |
| employees | 25 |
| stock_movements | 1.200 |
| **Total** | **5.795** |

## Hallazgos calculados desde los CSV

- Los 1.500 renglones de venta suman **22.910.326,42** unidades monetarias de importe extendido antes de filtrar por estado. El CSV no especifica moneda.
- Importe por estado de pedido: `Completed` **8.851.536,12**; `Confirmed` **4.690.625,47**; `Pending` **4.639.358,68**; `Cancelled` **4.728.806,15**. El valor confirmado más el pendiente o cancelado no debe presentarse como venta completada.
- El inventario actual suma **66.346 unidades** en 900 combinaciones producto/almacén. Aplicando el precio de lista, el valor estimado es **221.131.704,72**; no equivale a costo de inventario ni a un valor contable.
- Hay 1.200 movimientos, distribuidos equitativamente: 400 `Stock In`, 400 `Stock Out` y 400 `Adjustment`. La cantidad absoluta acumulada en el archivo es **18.446**; para `Adjustment` el origen no indica si cada valor suma o resta.
- Los pedidos de venta cubren del **2 de enero de 2026** al **16 de mayo de 2027**. Los movimientos cubren del **1 de enero de 2026** al **8 de septiembre de 2026**. La cobertura temporal de movimientos es menor, por lo que no debe suponerse que el libro de movimientos explica todo el saldo actual.
- La suma de pagos del archivo coincide con la suma de todas las líneas de ventas (**22.910.326,42**) en agregado, aunque no demuestra por sí sola conciliación por pedido o estado. Verificar con una consulta por pedido antes de sacar conclusiones de cobranza.

## Lectura del modelo y límites

La tabla de ventas debe analizarse por línea de producto y estado de pedido. Para ventas completadas, filtrar `Completed`; sumar todos los estados sobreestima el resultado finalizado. El saldo de `warehouse_inventory` es una instantánea operacional y `stock_movements` es un historial de eventos distinto. El dataset no incluye moneda, impuestos, descuentos, costos unitarios de inventario para existencias actuales ni reglas que permitan inferir el signo de `Adjustment`.

El título final del proyecto es **Data Warehouse para Gestión de Inventario y Ventas**, coherente con las entidades y medidas del ZIP, que contiene productos, clientes, almacenes, compras, ventas y stock.

## Reproducir

1. Importa el ZIP con el Job J01 a las tablas fuente.
2. Ejecuta `01_dw_inventario_schema.sql` y luego `02_etl_carga_dw.sql` en MySQL Workbench.
3. Ejecuta `03_exploracion_inventario.sql` para obtener resultados por mes, producto, cliente, almacén y empleado y revisar alertas de reposición.

Las cifras de este reporte se obtuvieron leyendo directamente los CSV descargados. Ejecuté `07_ejecutar_etl_exploracion.ps1` contra los 13 CSV: generó los ocho archivos de dimensiones/hechos y resultados de exploración; las ocho cantidades de filas coincidieron con su fuente en `datos_warehouse/reconciliacion_etl.csv`. La carga dentro de MySQL y la ejecución del Job en Talend aún quedan pendientes en el equipo local.
