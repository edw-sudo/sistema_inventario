import Data.List (intercalate)
import Text.Printf (printf)
import Text.Read (readMaybe)
import Data.Char (isDigit, isSpace)
import Control.Exception (IOException, try, evaluate)
import System.IO (hFlush, stdout)

-- ==================================================
-- DEFINICION DEL TIPO DE DATO PRODUCTO
-- ==================================================

data Producto = Producto {
    codigo :: String,
    nombre :: String,
    precio :: Int,
    stockActual :: Int,
    stockMinimo :: Int
} deriving (Show, Eq)

-- Lista de productos para pruebas

productos :: [Producto]
productos = [
    Producto "P001" "Arroz" 450 20 5,
    Producto "P002" "Azucar" 380 3 5,
    Producto "P003" "Aceite" 850 0 4,
    Producto "P004" "Leche" 420 15 5,
    Producto "P005" "Fideos" 250 2 5
    ]

-- Ruta del archivo de trabajo

rutaArchivo :: FilePath
rutaArchivo = "datos/productos_haskell.csv"

-- ==================================================
-- FUNCIONES DE PROCESAMIENTO DEL INVENTARIO
-- ==================================================

-- Calcular el valor individual de un producto

valorProducto :: Producto -> Int
valorProducto p = precio p * stockActual p

-- Calcular el valor total del inventario

valorInventario :: [Producto] -> Int
valorInventario lista = sum (map valorProducto lista)

-- Identificar productos con stock bajo

stockBajo :: [Producto] -> [Producto]
stockBajo = filter (\p ->
    stockActual p > 0 &&
    stockActual p < stockMinimo p)

-- Identificar productos agotados

agotados :: [Producto] -> [Producto]
agotados = filter (\p -> stockActual p == 0)

-- Identificar productos con stock suficiente

stockSuficiente :: [Producto] -> [Producto]
stockSuficiente = filter (\p ->
    stockActual p >= stockMinimo p)

-- Identificar productos que requieren reposicion

requierenReposicion :: [Producto] -> [Producto]
requierenReposicion = filter (\p ->
    stockActual p < stockMinimo p)

-- Calcular la cantidad necesaria para reponer

cantidadReposicion :: Producto -> Int
cantidadReposicion p =
    max 0 (stockMinimo p - stockActual p)

-- Calcular el total de unidades disponibles

totalUnidades :: [Producto] -> Int
totalUnidades lista = sum (map stockActual lista)

-- Convertir centimos a soles

convertirSoles :: Int -> Double
convertirSoles cantidad =
    fromIntegral cantidad / 100

-- Mostrar recomendacion de reposicion

mostrarReposicion :: Producto -> String
mostrarReposicion p =
    nombre p ++ ": " ++
    show (cantidadReposicion p) ++ " unidades"

-- ==================================================
-- VALIDACION Y GESTION DE PRODUCTOS
-- ==================================================

-- Validar campos de texto para el CSV

campoValido :: String -> Bool
campoValido texto =
    any (not . isSpace) texto &&
    all (`notElem` ",\"\r\n") texto

-- Validar los datos de un producto

productoValido :: Producto -> Bool
productoValido p =
    campoValido (codigo p) &&
    campoValido (nombre p) &&
    precio p > 0 &&
    stockActual p >= 0 &&
    stockMinimo p > 0

-- Verificar si existe un producto

existeProducto :: String -> [Producto] -> Bool
existeProducto cod lista =
    any (\p -> codigo p == cod) lista

-- Registrar un nuevo producto

registrarProducto :: Producto
                  -> [Producto]
                  -> Either String [Producto]

registrarProducto p lista
    | not (productoValido p) =
        Left "Datos del producto invalidos"

    | existeProducto (codigo p) lista =
        Left "El codigo ya existe"

    | otherwise =
        Right (lista ++ [p])

-- Actualizar las existencias

actualizarStock :: String
                -> Int
                -> [Producto]
                -> Either String [Producto]

actualizarStock cod cantidad lista
    | not (existeProducto cod lista) =
        Left "Producto no encontrado"

    | any stockInvalido lista =
        Left "Stock insuficiente"

    | otherwise =
        Right (map actualizar lista)

    where
        stockInvalido p =
            codigo p == cod &&
            stockActual p + cantidad < 0

        actualizar p
            | codigo p == cod =
                p {
                    stockActual =
                        stockActual p + cantidad
                }

            | otherwise = p

-- ==================================================
-- LECTURA DEL ARCHIVO CSV
-- ==================================================

-- Separar los campos de una linea CSV

separarCSV :: String -> [String]
separarCSV texto =
    case break (== ',') texto of
        (campo, []) ->
            [campo]

        (campo, _:resto) ->
            campo : separarCSV resto

-- Convertir el precio de soles a centimos

precioCentimos :: String -> Maybe Int
precioCentimos texto =
    case break (== '.') texto of

        (entero, '.':decimal)
            | not (null entero) &&
              all isDigit entero &&
              length decimal == 2 &&
              all isDigit decimal ->
                readMaybe (entero ++ decimal)

        _ -> Nothing

-- Convertir una linea CSV en un producto

convertirProducto :: String -> Either String Producto
convertirProducto linea =

    case separarCSV linea of

        [cod, nom, pre, stock, minimo] ->

            case (
                precioCentimos pre,
                readMaybe stock,
                readMaybe minimo
                ) of

                (Just p, Just s, Just m) ->

                    let producto =
                            Producto cod nom p s m

                    in if productoValido producto
                       then Right producto
                       else Left "Producto invalido"

                _ ->
                    Left "Datos numericos invalidos"

        _ ->
            Left "Formato CSV incorrecto"

-- Procesar las lineas del archivo mediante recursividad

procesarCSV :: [String] -> Either String [Producto]
procesarCSV = procesar []

    where
        procesar lista [] =
            Right lista

        procesar lista (linea:resto) = do

            producto <- convertirProducto linea

            nuevaLista <-
                registrarProducto producto lista

            procesar nuevaLista resto

-- Cargar productos desde el archivo CSV

cargarProductos :: FilePath
                -> IO (Either String [Producto])

cargarProductos ruta = do

    contenido <- readFile ruta

    -- Forzar la lectura completa del archivo

    _ <- evaluate (length contenido)

    case lines contenido of

        [] ->
            return (Left "Archivo vacio")

        encabezado:filas

            | encabezado ==
                "codigo,nombre,precio,stock_actual,stock_minimo" ->

                    return (
                        procesarCSV (
                            filter (not . null) filas
                        )
                    )

            | otherwise ->
                return (Left "Encabezado CSV incorrecto")

-- ==================================================
-- ALMACENAMIENTO PERMANENTE
-- ==================================================

-- Convertir centimos a precio decimal

formatearPrecio :: Int -> String
formatearPrecio cantidad =
    printf "%d.%02d"
        (cantidad `div` 100)
        (cantidad `mod` 100)

-- Convertir un producto en una linea CSV

productoCSV :: Producto -> String
productoCSV p = intercalate "," [
    codigo p,
    nombre p,
    formatearPrecio (precio p),
    show (stockActual p),
    show (stockMinimo p)
    ]

-- Convertir la lista de productos a formato CSV

generarCSV :: [Producto] -> String
generarCSV lista = unlines (
    "codigo,nombre,precio,stock_actual,stock_minimo"
    : map productoCSV lista
    )

-- Guardar los productos en un archivo

guardarProductos :: FilePath -> [Producto] -> IO ()
guardarProductos ruta lista =
    writeFile ruta (generarCSV lista)

-- ==================================================
-- FUNCIONES DE PRESENTACION
-- ==================================================

-- Solicitar un dato al usuario

solicitar :: String -> IO String
solicitar mensaje = do

    putStr mensaje
    hFlush stdout
    getLine

-- Mostrar un producto

mostrarProducto :: Producto -> IO ()
mostrarProducto p =

    putStrLn (
        codigo p ++ " | " ++
        nombre p ++ " | S/ " ++
        formatearPrecio (precio p) ++
        " | Stock: " ++
        show (stockActual p) ++
        " | Minimo: " ++
        show (stockMinimo p)
    )

-- Mostrar una lista de productos

mostrarProductos :: [Producto] -> IO ()

mostrarProductos [] =
    putStrLn "No se encontraron productos."

mostrarProductos lista =
    mapM_ mostrarProducto lista

-- Mostrar recomendaciones de reposicion

mostrarRecomendaciones :: [Producto] -> IO ()
mostrarRecomendaciones lista =

    case requierenReposicion lista of

        [] ->
            putStrLn "No se requiere reposicion."

        pendientes ->
            mapM_ (putStrLn . mostrarReposicion)
                pendientes

-- Mostrar el resumen del inventario

mostrarResumen :: [Producto] -> IO ()
mostrarResumen lista = do

    putStrLn "\n========================================"
    putStrLn "         RESUMEN DEL INVENTARIO"
    putStrLn "========================================"

    putStrLn ("Total de productos: " ++
        show (length lista))

    putStrLn ("Total de unidades: " ++
        show (totalUnidades lista))

    putStrLn ("Productos con stock bajo: " ++
        show (length (stockBajo lista)))

    putStrLn ("Productos agotados: " ++
        show (length (agotados lista)))

    putStrLn ("Productos con stock suficiente: " ++
        show (length (stockSuficiente lista)))

    putStrLn ("Productos que requieren reposicion: " ++
        show (length (requierenReposicion lista)))

    putStrLn ("Total de unidades a reponer: " ++
        show (sum (map cantidadReposicion lista)))

    putStrLn ("Valor total: S/ " ++
        formatearPrecio (valorInventario lista))

-- ==================================================
-- GESTION DE OPERACIONES
-- ==================================================

-- Guardar los cambios y continuar

guardarCambios :: [Producto]
               -> Either String [Producto]
               -> IO ()

guardarCambios listaAnterior resultado =

    case resultado of

        Left mensaje -> do

            putStrLn ("Error: " ++ mensaje)

            menu listaAnterior

        Right nuevaLista -> do

            guardado <- try
                (guardarProductos rutaArchivo nuevaLista)
                :: IO (Either IOException ())

            case guardado of

                Left _ -> do

                    putStrLn "Error al guardar el archivo."

                    menu listaAnterior

                Right () -> do

                    putStrLn "Operacion realizada correctamente."

                    menu nuevaLista

-- Registrar producto desde el menu

registrarDesdeMenu :: [Producto] -> IO ()
registrarDesdeMenu lista = do

    putStrLn "\nREGISTRAR PRODUCTO"

    cod <- solicitar "Codigo: "
    nom <- solicitar "Nombre: "
    pre <- solicitar "Precio (ejemplo 4.50): "
    stock <- solicitar "Stock actual: "
    minimo <- solicitar "Stock minimo: "

    case (
        precioCentimos pre,
        readMaybe stock,
        readMaybe minimo
        ) of

        (Just p, Just s, Just m) ->

            guardarCambios lista
                (registrarProducto
                    (Producto cod nom p s m) lista)

        _ -> do

            putStrLn "Datos ingresados invalidos."

            menu lista

-- Actualizar stock desde el menu

actualizarDesdeMenu :: [Producto] -> IO ()
actualizarDesdeMenu lista = do

    putStrLn "\nACTUALIZAR EXISTENCIAS"

    cod <- solicitar "Codigo del producto: "

    putStrLn "Cantidad positiva: ingreso."
    putStrLn "Cantidad negativa: retiro."

    cantidad <- solicitar "Cantidad: "

    case readMaybe cantidad of

        Just c ->

            guardarCambios lista
                (actualizarStock cod c lista)

        Nothing -> do

            putStrLn "Cantidad invalida."

            menu lista

-- ==================================================
-- MENU PRINCIPAL
-- ==================================================

menu :: [Producto] -> IO ()
menu lista = do

    putStrLn "\n========================================"
    putStrLn "    SISTEMA DE INVENTARIO - HASKELL"
    putStrLn "========================================"

    putStrLn "1. Consultar productos"
    putStrLn "2. Registrar producto"
    putStrLn "3. Actualizar existencias"
    putStrLn "4. Consultar productos con stock bajo"
    putStrLn "5. Consultar productos agotados"
    putStrLn "6. Calcular valor del inventario"
    putStrLn "7. Recomendar reposicion"
    putStrLn "8. Mostrar resumen del inventario"
    putStrLn "0. Salir"

    opcion <- solicitar "\nSeleccione una opcion: "

    case opcion of

        "1" -> do

            putStrLn "\nPRODUCTOS REGISTRADOS"

            mostrarProductos lista

            menu lista

        "2" ->

            registrarDesdeMenu lista

        "3" ->

            actualizarDesdeMenu lista

        "4" -> do

            putStrLn "\nPRODUCTOS CON STOCK BAJO"

            mostrarProductos (stockBajo lista)

            menu lista

        "5" -> do

            putStrLn "\nPRODUCTOS AGOTADOS"

            mostrarProductos (agotados lista)

            menu lista

        "6" -> do

            putStrLn ("\nValor total: S/ " ++
                formatearPrecio (valorInventario lista))

            menu lista

        "7" -> do

            putStrLn "\nRECOMENDACIONES DE REPOSICION"

            mostrarRecomendaciones lista

            menu lista

        "8" -> do

            mostrarResumen lista

            menu lista

        "0" ->

            putStrLn "Programa finalizado."

        _ -> do

            putStrLn "Opcion invalida."

            menu lista

-- ==================================================
-- FUNCION PRINCIPAL
-- ==================================================

main :: IO ()
main = do

    carga <- try (do

        resultado <- cargarProductos rutaArchivo

        evaluate resultado

        ) :: IO (Either IOException
                (Either String [Producto]))

    case carga of

        Left _ ->

            putStrLn "Error al leer el archivo CSV."

        Right (Left mensaje) ->

            putStrLn ("Error: " ++ mensaje)

        Right (Right lista) ->

            menu lista