# Data Warehouse para Gestión de Inventario y Ventas

Proyecto académico de almacenamiento dimensional y exploración de datos de inventario y ventas. El conjunto fuente es sintético y educativo; contiene 5.795 filas en 13 archivos CSV. Fuente y atribución: [Hariharans1971/inventory-management-system](https://github.com/Hariharans1971/inventory-management-system). El conjunto original no se replica en este repositorio; descárgalo desde la fuente indicada.

## Qué incluye

- `00_esquema_fuente.sql`: esquema relacional de origen para MySQL 8.
- `01_dw_inventario_schema.sql`: esquema físico del datamart.
- `02_etl_carga_dw.sql`: transformación desde tablas de origen ya cargadas en MySQL.
- `07_ejecutar_etl_exploracion.ps1`: ETL reproducible de los CSV a dimensiones, hechos y resultados de exploración.
- `03_exploracion_inventario.sql`: consultas de análisis para el datamart.
- `index.html`: tablero de exploración publicable como sitio estático.
- `04_guia_talend_y_ejecucion.md` y `05_resultados_exploracion.md`: instrucciones y análisis.

## Modelo dimensional

Cinco dimensiones: producto, cliente, tiempo, almacén y empleado. Hechos: ventas por línea y movimientos por registro. `Fact_Existencia_Actual` conserva aparte la instantánea de inventario, porque una existencia actual no es un movimiento histórico.

## Ejecutar el ETL desde CSV

Requisitos: Windows PowerShell y una copia extraída de los 13 CSV originales en una carpeta `inventory_management_datasets`.

```powershell
.\07_ejecutar_etl_exploracion.ps1 `
  -SourcePath "RUTA\inventory_management_datasets" `
  -OutputPath "RUTA\datos_warehouse"
```

La ejecución genera cinco `Dim_*.csv`, tres `Fact_*.csv`, indicadores, resultados de exploración y `reconciliacion_etl.csv`. La prueba de referencia procesó 5.795 filas y concilió las ocho tablas del datamart.

Para MySQL: crea el datamart con `01_dw_inventario_schema.sql`; importa primero las cinco dimensiones y después los tres hechos; finalmente ejecuta `03_exploracion_inventario.sql`. Si ya cargaste las tablas de origen, puedes usar `00_esquema_fuente.sql` para preparar el esquema fuente y `02_etl_carga_dw.sql` para transformar desde MySQL.

## Lectura de resultados

Ventas completadas: 8.851.536,12 (moneda no indicada). Existencias: 66.346 unidades. Valor estimado a precio de lista: 221.131.704,72; no representa costo contable. Los ajustes de inventario se conservan sin signo porque el origen no indica si suman o restan.

## Publicar el tablero

El archivo `index.html` es estático y no requiere servidor de base de datos. Al habilitar GitHub Pages para la rama principal y la carpeta raíz, el tablero se sirve como página web. El repositorio y el tablero comparten este código fuente y pueden mantenerse accesibles durante la entrega del curso.
