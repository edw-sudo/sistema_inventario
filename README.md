# Sistema de control de inventario y recomendación de reposición

Proyecto del curso **Lenguajes de Programación**. Resuelve el mismo problema, el control de inventario de una bodega, con tres paradigmas de programación:

| Paradigma | Lenguaje | Archivo |
|---|---|---|
| Funcional | Haskell | `funcional/inventario.hs` |
| Lógico | Prolog (SWI-Prolog) | `logica/inventario.pl` |
| Multiparadigma | Python | `multiparadigma/inventario.py` |

Los tres programas implementan los mismos ocho requerimientos funcionales:

1. Registrar productos
2. Consultar productos
3. Actualizar existencias (ingresos y retiros)
4. Identificar productos con stock bajo
5. Identificar productos agotados
6. Calcular el valor del inventario
7. Recomendar reposición
8. Generar un resumen del inventario

## Requisitos

- [GHC / runghc](https://www.haskell.org/ghcup/) para Haskell
- [SWI-Prolog](https://www.swi-prolog.org/download/stable) para Prolog
- [Python 3](https://www.python.org/downloads/) con NumPy y Pandas:

```powershell
pip install numpy pandas
```

## Ejecución

Desde la carpeta raíz del proyecto:

```powershell
runghc .\funcional\inventario.hs
swipl -q -s .\logica\inventario.pl -g main -t halt
python .\multiparadigma\inventario.py
```

Cada programa muestra un menú de consola y guarda sus datos en su propio archivo CSV dentro de `datos/`.

## Prueba comparativa

El script ejecuta los tres programas con las mismas entradas y compara sus resultados:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\pruebas\comparar_paradigmas.ps1
```

Resultado esperado:

```
Lenguaje Productos Unidades StockBajo Agotados ValorTotal Estado
-------- --------- -------- --------- -------- ---------- ------
Haskell          7       56         2        1     197.40 PASS
Prolog           7       56         2        1     197.40 PASS
Python           7       56         2        1     197.40 PASS
```

Las evidencias de cada ejecución se guardan en `pruebas/comparativa_<fecha>/`.

## Estructura

```
sistema_inventario/
├── datos/               # productos.csv (datos iniciales) y un CSV de trabajo por lenguaje
├── funcional/           # Implementación en Haskell
├── logica/              # Implementación en Prolog
├── multiparadigma/      # Implementación en Python
└── pruebas/             # Script de comparación y evidencias
```

## Datos

Los datos de `datos/productos.csv` son simulados. Los precios están en soles y se procesan internamente en céntimos enteros.
