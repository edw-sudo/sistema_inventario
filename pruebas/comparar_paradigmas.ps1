$ErrorActionPreference = "Stop"

# ==================================================
# CONFIGURACION
# ==================================================

$Raiz = Split-Path -Parent $PSScriptRoot

$Fecha = Get-Date -Format "yyyyMMdd_HHmmss"

$Resultados = Join-Path $Raiz "pruebas\comparativa_$Fecha"

$Trabajo = Join-Path $Resultados "trabajo"

New-Item -ItemType Directory -Path $Resultados -Force |
    Out-Null

New-Item -ItemType Directory -Path "$Trabajo\datos" -Force |
    Out-Null

# ==================================================
# VERIFICAR ENTORNOS
# ==================================================

foreach ($Comando in @("runghc", "swipl", "python")) {

    if (-not (Get-Command $Comando -ErrorAction SilentlyContinue)) {

        throw "Comando no encontrado: $Comando"

    }

}

# ==================================================
# PREPARAR DATOS IDENTICOS
# ==================================================

$Original = Join-Path $Raiz "datos\productos.csv"

foreach ($Lenguaje in @("haskell", "prolog", "python")) {

    Copy-Item $Original "$Trabajo\datos\productos_$Lenguaje.csv"

}

# ==================================================
# DEFINIR CASOS DE PRUEBA
# ==================================================

$Entradas = @(
    "8"

    "1"

    "2"
    "P006"
    "Pan"
    "1.00"
    "10"
    "5"

    "2"
    "P007"
    "Agua"
    "1.50"
    "3"
    "3"

    "2"
    "P007"
    "Agua"
    "1.50"
    "3"
    "3"

    "3"
    "P001"
    "5"

    "3"
    "P001"
    "-2"

    "3"
    "P001"
    "-30"

    "3"
    "P999"
    "10"

    "2"
    "P008"
    "Galleta"
    "-2.50"
    "10"
    "5"

    "2"
    "P008"
    "Galleta"
    "2.50"
    "-10"
    "5"

    "4"
    "5"
    "6"
    "7"
    "8"
    "0"
)

$Entradas | Set-Content "$Resultados\entradas.txt"

# ==================================================
# EJECUTAR LAS TRES IMPLEMENTACIONES
# ==================================================

$Sistemas = @(
    @{
        Lenguaje = "Haskell"
        Archivo = "haskell"
        Comando = "runghc"
        Argumentos = @(
            "$Raiz\funcional\inventario.hs"
        )
    }

    @{
        Lenguaje = "Prolog"
        Archivo = "prolog"
        Comando = "swipl"
        Argumentos = @(
            "-q"
            "-s"
            "$Raiz\logica\inventario.pl"
            "-g"
            "main"
            "-t"
            "halt"
        )
    }

    @{
        Lenguaje = "Python"
        Archivo = "python"
        Comando = "python"
        Argumentos = @(
            "$Raiz\multiparadigma\inventario.py"
        )
    }
)

$Ejecuciones = @{}

Push-Location $Trabajo

try {

    foreach ($Sistema in $Sistemas) {

        Write-Host "Ejecutando $($Sistema.Lenguaje)..." `
            -ForegroundColor Cyan

        $Comando = $Sistema.Comando
        $Argumentos = $Sistema.Argumentos
        $Archivo = $Sistema.Archivo

        $Entradas |
            & $Comando @Argumentos `
            2> "$Resultados\errores_$Archivo.txt" |
            Out-File "$Resultados\salida_$Archivo.txt" `
                -Encoding utf8

        $CodigoSalida = $LASTEXITCODE

        $Ejecuciones[$Archivo] = $CodigoSalida

        Write-Host "Codigo de salida: $CodigoSalida"

    }

}
finally {

    Pop-Location

}

# ==================================================
# RESULTADO ESPERADO DEL INVENTARIO
# ==================================================

$Esperado = @(
    "P001,Arroz,4.50,23,5"
    "P002,Azucar,3.80,3,5"
    "P003,Aceite,8.50,0,4"
    "P004,Leche,4.20,15,5"
    "P005,Fideos,2.50,2,5"
    "P006,Pan,1.00,10,5"
    "P007,Agua,1.50,3,3"
)

# ==================================================
# COMPARAR RESULTADOS
# ==================================================

$Reporte = foreach ($Sistema in $Sistemas) {

    $Archivo = $Sistema.Archivo

    $RutaCSV = "$Trabajo\datos\productos_$Archivo.csv"

    $Salida = Get-Content `
        "$Resultados\salida_$Archivo.txt" -Raw

    $Productos = @(Import-Csv $RutaCSV)

    $TotalProductos = $Productos.Count

    $TotalUnidades = 0
    $ValorTotal = [decimal]0
    $StockBajo = 0
    $Agotados = 0
    $Suficientes = 0
    $Reposicion = 0
    $UnidadesReponer = 0

    foreach ($Producto in $Productos) {

        $Stock = [int]$Producto.stock_actual
        $Minimo = [int]$Producto.stock_minimo

        $Precio = [decimal]::Parse(
            $Producto.precio,
            [Globalization.CultureInfo]::InvariantCulture
        )

        $TotalUnidades += $Stock
        $ValorTotal += $Precio * $Stock

        if ($Stock -eq 0) {

            $Agotados++

        }
        elseif ($Stock -lt $Minimo) {

            $StockBajo++

        }
        else {

            $Suficientes++

        }

        if ($Stock -lt $Minimo) {

            $Reposicion++

            $UnidadesReponer += $Minimo - $Stock

        }

    }

    $Actual = @(
        $Productos |
        Sort-Object codigo |
        ForEach-Object {

            "$($_.codigo),$($_.nombre),$($_.precio)," +
            "$($_.stock_actual),$($_.stock_minimo)"

        }
    )

    $Diferencias = Compare-Object $Esperado $Actual

    $ValidarDatos = (
        $null -eq $Diferencias -and
        $TotalProductos -eq 7
    )

    $ValidarResumen = (
        $Salida -match "Total de productos: 7" -and
        $Salida -match "Total de unidades: 56" -and
        $Salida -match "Productos con stock bajo: 2" -and
        $Salida -match "Productos agotados: 1" -and
        $Salida -match "Productos con stock suficiente: 4" -and
        $Salida -match "Productos que requieren reposicion: 3" -and
        $Salida -match "Total de unidades a reponer: 9" -and
        $Salida -match "Valor total: S/ 197\.40"
    )

    $ValidarErrores = (
        $Salida -match "El codigo ya existe" -and
        $Salida -match "Stock insuficiente" -and
        $Salida -match "Producto no encontrado"
    )

    $Estado = if (
        $ValidarDatos -and
        $ValidarResumen -and
        $ValidarErrores -and
        $Ejecuciones[$Archivo] -eq 0
    ) {

        "PASS"

    }
    else {

        "FAIL"

    }

    Copy-Item $RutaCSV `
        "$Resultados\inventario_final_$Archivo.csv"

    [PSCustomObject]@{
        Lenguaje = $Sistema.Lenguaje
        Productos = $TotalProductos
        Unidades = $TotalUnidades
        StockBajo = $StockBajo
        Agotados = $Agotados
        Suficientes = $Suficientes
        Reposicion = $Reposicion
        UnidadesReponer = $UnidadesReponer
        ValorTotal = $ValorTotal
        DatosCorrectos = $ValidarDatos
        ResumenCorrecto = $ValidarResumen
        ErroresControlados = $ValidarErrores
        CodigoSalida = $Ejecuciones[$Archivo]
        Estado = $Estado
    }

}

# ==================================================
# GENERAR REPORTE
# ==================================================

$Reporte |
    Export-Csv "$Resultados\reporte_comparativo.csv" `
        -NoTypeInformation `
        -Encoding UTF8

$Reporte |
    ConvertTo-Json -Depth 5 |
    Set-Content "$Resultados\reporte_comparativo.json" `
        -Encoding UTF8

Write-Host "`nRESULTADO COMPARATIVO" `
    -ForegroundColor Cyan

$Reporte |
    Format-Table Lenguaje, Productos, Unidades, `
        StockBajo, Agotados, ValorTotal, Estado `
        -AutoSize

Write-Host "`nEvidencias almacenadas en:" `
    -ForegroundColor Green

Write-Host $Resultados