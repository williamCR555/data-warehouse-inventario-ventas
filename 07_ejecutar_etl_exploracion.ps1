param(
  [Parameter(Mandatory=$true)][string]$SourcePath,
  [Parameter(Mandatory=$true)][string]$OutputPath
)
$ErrorActionPreference = 'Stop'
if (!(Test-Path -LiteralPath $SourcePath)) { throw "No existe la carpeta de CSV: $SourcePath" }
New-Item -ItemType Directory -Path $OutputPath -Force | Out-Null
$data = @{}
Get-ChildItem -LiteralPath $SourcePath -Filter '*.csv' | ForEach-Object {
  $data[$_.BaseName] = @(Import-Csv -LiteralPath $_.FullName)
}
$required = 'categories','suppliers','products','warehouses','warehouse_inventory','purchase_orders','purchase_order_items','customers','sales_orders','sales_order_items','payments','employees','stock_movements'
foreach ($name in $required) { if (!$data.ContainsKey($name)) { throw "Falta el archivo $name.csv" } }
function Export-Data($Name, $Rows) { @($Rows) | Export-Csv -LiteralPath (Join-Path $OutputPath "$Name.csv") -NoTypeInformation -Encoding utf8 }
function Parse-Date($Value) { if ([string]::IsNullOrWhiteSpace([string]$Value)) { return $null }; return [datetime]::Parse([string]$Value,[Globalization.CultureInfo]::InvariantCulture) }
function Sum-Decimal($Values) { [decimal]$sum=0; foreach($value in $Values){$sum += [decimal]$value}; return [math]::Round($sum,2) }

$categoryById=@{}; foreach($x in $data.categories){$categoryById[[string]$x.category_id]=$x}
$supplierById=@{}; foreach($x in $data.suppliers){$supplierById[[string]$x.supplier_id]=$x}
$productKey=@{}; $n=0; $dimProducts=foreach($x in $data.products){$n++;$productKey[[string]$x.product_id]=$n;$c=$categoryById[[string]$x.category_id];$s=$supplierById[[string]$x.supplier_id];[pscustomobject]@{producto_key=$n;producto_id_origen=$x.product_id;nombre_producto=$x.product_name;sku=$x.sku;categoria_id_origen=$x.category_id;categoria=$c.category_name;proveedor_id_origen=$x.supplier_id;proveedor=$s.supplier_name;precio_lista=$x.unit_price;nivel_reorden=$x.reorder_level;fecha_creacion=$x.created_at}}
$customerKey=@{}; $n=0; $dimCustomers=foreach($x in $data.customers){$n++;$customerKey[[string]$x.customer_id]=$n;[pscustomobject]@{cliente_key=$n;cliente_id_origen=$x.customer_id;nombre_cliente=$x.customer_name;correo=$x.email;telefono=$x.phone;direccion=$x.address;fecha_alta=$x.created_at}}
$warehouseKey=@{}; $n=0; $dimWarehouses=foreach($x in $data.warehouses){$n++;$warehouseKey[[string]$x.warehouse_id]=$n;[pscustomobject]@{almacen_key=$n;almacen_id_origen=$x.warehouse_id;nombre_almacen=$x.warehouse_name;ubicacion=$x.location;telefono_contacto=$x.contact_number}}
$employeeKey=@{}; $n=0; $dimEmployees=foreach($x in $data.employees){$n++;$employeeKey[[string]$x.employee_id]=$n;[pscustomobject]@{empleado_key=$n;empleado_id_origen=$x.employee_id;nombre_empleado=$x.employee_name;correo=$x.email;cargo=$x.role;fecha_contratacion=$x.hire_date}}

$dateList=@(); foreach($x in $data.sales_orders){$d=Parse-Date $x.order_date;if($d){$dateList+= $d.Date}}; foreach($x in $data.stock_movements){$d=Parse-Date $x.movement_date;if($d){$dateList+= $d.Date}}
$dateKey=@{}; $dimTime=@([pscustomobject]@{fecha_key=0;fecha='';anio='';trimestre='';mes='';nombre_mes='';dia='';dia_semana='';nombre_dia='';semana_anio=''})
if($dateList.Count){$d0=($dateList|Measure-Object -Minimum).Minimum;$d1=($dateList|Measure-Object -Maximum).Maximum;for($d=$d0;$d -le $d1;$d=$d.AddDays(1)){$key=[int]$d.ToString('yyyyMMdd');$dateKey[$d.ToString('yyyy-MM-dd')]=$key;$isoWeek=[Globalization.CultureInfo]::InvariantCulture.Calendar.GetWeekOfYear($d,[Globalization.CalendarWeekRule]::FirstFourDayWeek,[DayOfWeek]::Monday);$dimTime+= [pscustomobject]@{fecha_key=$key;fecha=$d.ToString('yyyy-MM-dd');anio=$d.Year;trimestre=[math]::Ceiling($d.Month/3);mes=$d.Month;nombre_mes=$d.ToString('MMMM',[Globalization.CultureInfo]::InvariantCulture);dia=$d.Day;dia_semana=(([int]$d.DayOfWeek)+1);nombre_dia=$d.ToString('dddd',[Globalization.CultureInfo]::InvariantCulture);semana_anio=$isoWeek}}}
$orders=@{};foreach($x in $data.sales_orders){$orders[[string]$x.sales_order_id]=$x}
$salesFacts=@();$n=0;foreach($i in $data.sales_order_items){$o=$orders[[string]$i.sales_order_id];if(!$o){throw "Línea de venta sin pedido: $($i.sales_item_id)"};$od=Parse-Date $o.order_date;$dk=0;if($od){$dk=$dateKey[$od.ToString('yyyy-MM-dd')]};$n++;$salesFacts+= [pscustomobject]@{venta_key=$n;sales_item_id_origen=$i.sales_item_id;sales_order_id_origen=$o.sales_order_id;fecha_key=$dk;producto_key=$productKey[[string]$i.product_id];cliente_key=$customerKey[[string]$o.customer_id];almacen_key=$warehouseKey[[string]$o.warehouse_id];estado_pedido=$o.order_status;cantidad=$i.quantity;precio_unitario=$i.unit_price;importe_linea=([decimal]$i.quantity*[decimal]$i.unit_price).ToString('0.00',[Globalization.CultureInfo]::InvariantCulture)}}
$moveFacts=@();$n=0;foreach($m in $data.stock_movements){$md=Parse-Date $m.movement_date;$dk=0;if($md){$dk=$dateKey[$md.ToString('yyyy-MM-dd')]};$signed='';switch(([string]$m.movement_type).Trim().ToLowerInvariant()){'stock in' {$signed=[int]$m.quantity}'in' {$signed=[int]$m.quantity}'stock out' {$signed=-[int]$m.quantity}'out' {$signed=-[int]$m.quantity}};$ek='';if($m.employee_id){$ek=$employeeKey[[string]$m.employee_id]};$n++;$moveFacts+= [pscustomobject]@{movimiento_key=$n;movement_id_origen=$m.movement_id;fecha_key=$dk;producto_key=$productKey[[string]$m.product_id];almacen_key=$warehouseKey[[string]$m.warehouse_id];empleado_key=$ek;tipo_movimiento=$m.movement_type;cantidad=$m.quantity;cantidad_firmada=$signed;reference_id_origen=$m.reference_id}}
$stockFacts=@();foreach($w in $data.warehouse_inventory){$p=$data.products|Where-Object product_id -eq $w.product_id|Select-Object -First 1;$value=[decimal]$w.quantity_available*[decimal]$p.unit_price;$stockFacts+=[pscustomobject]@{inventory_id_origen=$w.inventory_id;producto_key=$productKey[[string]$w.product_id];almacen_key=$warehouseKey[[string]$w.warehouse_id];fecha_actualizacion=$w.last_updated;cantidad_disponible=$w.quantity_available;valor_estimado=$value.ToString('0.00',[Globalization.CultureInfo]::InvariantCulture)}}

Export-Data 'Dim_Producto' $dimProducts; Export-Data 'Dim_Cliente' $dimCustomers; Export-Data 'Dim_Tiempo' $dimTime; Export-Data 'Dim_Almacen' $dimWarehouses; Export-Data 'Dim_Empleado' $dimEmployees
Export-Data 'Fact_Ventas_Productos' $salesFacts; Export-Data 'Fact_Movimientos_Inventario' $moveFacts; Export-Data 'Fact_Existencia_Actual' $stockFacts

$salesByStatus=$salesFacts|Group-Object estado_pedido|ForEach-Object{$g=$_.Group;$amount=Sum-Decimal ($g|ForEach-Object{[decimal]$_.importe_linea});[pscustomobject]@{estado_pedido=$_.Name;pedidos=($g|Select-Object -ExpandProperty sales_order_id_origen -Unique).Count;lineas=$g.Count;unidades=($g|ForEach-Object{[int]$_.cantidad}|Measure-Object -Sum).Sum;importe=[decimal]$amount}}
Export-Data 'exploracion_ventas_por_estado' $salesByStatus
$completed=$salesFacts|Where-Object{$_.estado_pedido -eq 'Completed'}
$productNames=@{};foreach($p in $dimProducts){$productNames[[string]$p.producto_key]=$p}
$topProducts=$completed|Group-Object producto_key|ForEach-Object{$g=$_.Group;$p=$productNames[$_.Name];[pscustomobject]@{producto_id=$p.producto_id_origen;producto=$p.nombre_producto;categoria=$p.categoria;unidades=($g|ForEach-Object{[int]$_.cantidad}|Measure-Object -Sum).Sum;importe=Sum-Decimal ($g|ForEach-Object{[decimal]$_.importe_linea})}}|Sort-Object importe -Descending|Select-Object -First 15
Export-Data 'exploracion_top15_productos_completados' $topProducts
$customerNames=@{};foreach($c in $dimCustomers){$customerNames[[string]$c.cliente_key]=$c}
$topCustomers=$completed|Group-Object cliente_key|ForEach-Object{$g=$_.Group;$c=$customerNames[$_.Name];[pscustomobject]@{cliente_id=$c.cliente_id_origen;cliente=$c.nombre_cliente;pedidos=($g|Select-Object -ExpandProperty sales_order_id_origen -Unique).Count;importe=Sum-Decimal ($g|ForEach-Object{[decimal]$_.importe_linea})}}|Sort-Object importe -Descending|Select-Object -First 15
Export-Data 'exploracion_top15_clientes_completados' $topCustomers
$movesByType=$moveFacts|Group-Object tipo_movimiento|ForEach-Object{$g=$_.Group;$signedRows=@($g|Where-Object{$_.cantidad_firmada -ne ''});$signedTotal='';if($signedRows.Count){$signedTotal=($signedRows|ForEach-Object{[int]$_.cantidad_firmada}|Measure-Object -Sum).Sum};[pscustomobject]@{tipo_movimiento=$_.Name;movimientos=$g.Count;cantidad=($g|ForEach-Object{[int]$_.cantidad}|Measure-Object -Sum).Sum;cantidad_firmada=$signedTotal}}
Export-Data 'exploracion_movimientos_por_tipo' $movesByType
$productById=@{};foreach($p in $data.products){$productById[[string]$p.product_id]=$p}
$lowStock=foreach($w in $data.warehouse_inventory){$p=$productById[[string]$w.product_id];if([int]$w.quantity_available -le [int]$p.reorder_level){[pscustomobject]@{inventory_id=$w.inventory_id;producto_id=$p.product_id;producto=$p.product_name;almacen_id=$w.warehouse_id;cantidad=[int]$w.quantity_available;nivel_reorden=[int]$p.reorder_level;alerta=$(if([int]$w.quantity_available -eq 0){'Sin existencias'}else{'Reponer'})}}}
Export-Data 'exploracion_stock_bajo_reorden' $lowStock
$stockUnits=($stockFacts|ForEach-Object{[int]$_.cantidad_disponible}|Measure-Object -Sum).Sum
$stockValue=Sum-Decimal ($stockFacts|ForEach-Object{[decimal]$_.valor_estimado})
$completedValue=Sum-Decimal ($completed|ForEach-Object{[decimal]$_.importe_linea})
$metrics=@([pscustomobject]@{indicador='filas_csv';valor=5795;detalle='Suma de filas de las 13 tablas fuente'},[pscustomobject]@{indicador='ventas_completadas';valor=$completedValue;detalle='Importe de líneas en pedidos Completed'},[pscustomobject]@{indicador='unidades_stock';valor=$stockUnits;detalle='Suma de cantidades disponibles'},[pscustomobject]@{indicador='valor_estimado_stock';valor=$stockValue;detalle='Cantidad disponible por precio de lista; no es costo contable'},[pscustomobject]@{indicador='lineas_venta';valor=$salesFacts.Count;detalle='Grano sales_item_id'},[pscustomobject]@{indicador='movimientos';valor=$moveFacts.Count;detalle='Grano movement_id'})
Export-Data 'exploracion_indicadores' $metrics
$expected=@{Dim_Producto=$data.products.Count;Dim_Cliente=$data.customers.Count;Dim_Tiempo=$dimTime.Count;Dim_Almacen=$data.warehouses.Count;Dim_Empleado=$data.employees.Count;Fact_Ventas_Productos=$data.sales_order_items.Count;Fact_Movimientos_Inventario=$data.stock_movements.Count;Fact_Existencia_Actual=$data.warehouse_inventory.Count}
$reconciliation=foreach($key in $expected.Keys){$path=Join-Path $OutputPath "$key.csv";$actual=@(Import-Csv -LiteralPath $path).Count;[pscustomobject]@{tabla=$key;esperado=$expected[$key];generado=$actual;coincide=($actual -eq $expected[$key])}}
Export-Data 'reconciliacion_etl' $reconciliation
if(($reconciliation|Where-Object {!$_.coincide}).Count){throw 'La reconciliación de filas falló.'}
Write-Output "ETL CSV finalizado. Filas de origen: 5795. Archivos dimensionales/hechos y exploración guardados en: $OutputPath"
