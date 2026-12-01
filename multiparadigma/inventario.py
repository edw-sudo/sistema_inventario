import csv
import os
import re
import sys
from pathlib import Path

import numpy as np
import pandas as pd


# ==================================================
# CONFIGURACION
# ==================================================

RUTA_ARCHIVO = Path("datos/productos_python.csv")

COLUMNAS = [
    "codigo",
    "nombre",
    "precio",
    "stock_actual",
    "stock_minimo"
]


# ==================================================
# FUNCIONES DE VALIDACION Y CONVERSION
# ==================================================

def campo_valido(texto):
    return (
        isinstance(texto, str)
        and bool(texto.strip())
        and not any(c in texto for c in ',\"\r\n')
    )


def precio_centimos(texto):
    texto = str(texto)

    if not re.fullmatch(r"[0-9]+(?:\.[0-9]{1,2})?", texto):
        raise ValueError("Precio invalido")

    partes = texto.split(".")

    entero = int(partes[0])

    decimal = partes[1] if len(partes) == 2 else ""

    return entero * 100 + int(decimal.ljust(2, "0"))


def formatear_precio(centimos):
    entero, decimal = divmod(centimos, 100)

    return f"{entero}.{decimal:02d}"


# ==================================================
# PROGRAMACION ORIENTADA A OBJETOS
# ==================================================

class Producto:

    def __init__(
        self,
        codigo,
        nombre,
        precio,
        stock_actual,
        stock_minimo
    ):

        self.codigo = codigo
        self.nombre = nombre
        self.precio = precio
        self.stock_actual = stock_actual
        self.stock_minimo = stock_minimo

        self.validar()

    # Validar los datos del producto

    def validar(self):

        if not campo_valido(self.codigo):
            raise ValueError("Codigo invalido")

        if not campo_valido(self.nombre):
            raise ValueError("Nombre invalido")

        if type(self.precio) is not int or self.precio <= 0:
            raise ValueError("El precio debe ser mayor que cero")

        if (
            type(self.stock_actual) is not int
            or self.stock_actual < 0
        ):
            raise ValueError("Stock actual invalido")

        if (
            type(self.stock_minimo) is not int
            or self.stock_minimo <= 0
        ):
            raise ValueError("Stock minimo invalido")

    # Calcular el valor individual

    def valor(self):
        return self.precio * self.stock_actual

    # Determinar el estado del stock

    def estado(self):

        if self.stock_actual == 0:
            return "Agotado"

        if self.stock_actual < self.stock_minimo:
            return "Stock bajo"

        return "Stock suficiente"

    # Determinar si requiere reposicion

    def requiere_reposicion(self):
        return self.stock_actual < self.stock_minimo

    # Calcular la cantidad necesaria para reponer

    def cantidad_reposicion(self):
        return max(0, self.stock_minimo - self.stock_actual)

    # Actualizar existencias

    def actualizar_stock(self, cantidad):

        if type(cantidad) is not int:
            raise ValueError("Cantidad invalida")

        nuevo_stock = self.stock_actual + cantidad

        if nuevo_stock < 0:
            raise ValueError("Stock insuficiente")

        self.stock_actual = nuevo_stock

    # Convertir el producto en un diccionario

    def convertir_diccionario(self):

        return {
            "codigo": self.codigo,
            "nombre": self.nombre,
            "precio": formatear_precio(self.precio),
            "stock_actual": self.stock_actual,
            "stock_minimo": self.stock_minimo
        }

    # Representacion del producto

    def __str__(self):

        return (
            f"{self.codigo} | "
            f"{self.nombre} | "
            f"S/ {formatear_precio(self.precio)} | "
            f"Stock: {self.stock_actual} | "
            f"Minimo: {self.stock_minimo}"
        )


# ==================================================
# PROGRAMACION FUNCIONAL
# ==================================================

# Calcular el valor individual de un producto

def valor_producto(producto):
    return producto.precio * producto.stock_actual


# Calcular el valor total mediante map y sum

def valor_inventario(productos):
    return sum(map(valor_producto, productos))


# Identificar productos con stock bajo mediante filter

def stock_bajo(productos):

    return list(filter(
        lambda p: 0 < p.stock_actual < p.stock_minimo,
        productos
    ))


# Identificar productos agotados

def agotados(productos):

    return list(filter(
        lambda p: p.stock_actual == 0,
        productos
    ))


# Identificar productos con stock suficiente

def stock_suficiente(productos):

    return list(filter(
        lambda p: p.stock_actual >= p.stock_minimo,
        productos
    ))


# Identificar productos que requieren reposicion

def requieren_reposicion(productos):

    return list(filter(
        lambda p: p.stock_actual < p.stock_minimo,
        productos
    ))


# Calcular la cantidad necesaria para reponer

def cantidad_reposicion(producto):

    return max(
        0,
        producto.stock_minimo - producto.stock_actual
    )


# ==================================================
# CLASE INVENTARIO
# ==================================================

class Inventario:

    def __init__(self, ruta):

        self.ruta = Path(ruta)
        self._productos = []

    # Consultar los productos registrados

    @property
    def productos(self):
        return tuple(self._productos)

    # Buscar un producto por su codigo

    def buscar_producto(self, codigo):

        return next(
            (
                p for p in self._productos
                if p.codigo == codigo
            ),
            None
        )

    # Verificar si existe un producto

    def existe_producto(self, codigo):

        return self.buscar_producto(codigo) is not None

    # Registrar un producto

    def registrar_producto(self, producto):

        producto.validar()

        if self.existe_producto(producto.codigo):
            raise ValueError("El codigo ya existe")

        self._productos.append(producto)

        try:
            self.guardar_productos()

        except Exception:
            self._productos.pop()
            raise

    # Actualizar las existencias

    def actualizar_stock(self, codigo, cantidad):

        producto = self.buscar_producto(codigo)

        if producto is None:
            raise ValueError("Producto no encontrado")

        stock_anterior = producto.stock_actual

        producto.actualizar_stock(cantidad)

        try:
            self.guardar_productos()

        except Exception:
            producto.stock_actual = stock_anterior
            raise

    # ==================================================
    # LECTURA DEL CSV MEDIANTE PANDAS
    # ==================================================

    def cargar_productos(self):

        datos = pd.read_csv(
            self.ruta,
            dtype=str,
            keep_default_na=False
        )

        if list(datos.columns) != COLUMNAS:
            raise ValueError("Encabezado CSV incorrecto")

        productos = []
        codigos = set()

        for fila in datos.to_dict(orient="records"):

            producto = Producto(
                fila["codigo"],
                fila["nombre"],
                precio_centimos(fila["precio"]),
                int(fila["stock_actual"]),
                int(fila["stock_minimo"])
            )

            if producto.codigo in codigos:
                raise ValueError(
                    f"Codigo duplicado: {producto.codigo}"
                )

            codigos.add(producto.codigo)

            productos.append(producto)

        self._productos = productos

    # ==================================================
    # ALMACENAMIENTO MEDIANTE PANDAS
    # ==================================================

    def guardar_productos(self):

        registros = list(map(
            lambda p: p.convertir_diccionario(),
            self._productos
        ))

        datos = pd.DataFrame(
            registros,
            columns=COLUMNAS
        )

        archivo_temporal = self.ruta.with_suffix(".tmp")

        try:

            datos.to_csv(
                archivo_temporal,
                index=False,
                encoding="utf-8",
                quoting=csv.QUOTE_MINIMAL
            )

            archivo_temporal.replace(self.ruta)

        finally:

            if archivo_temporal.exists():
                archivo_temporal.unlink()

    # ==================================================
    # PROCESAMIENTO MEDIANTE NUMPY
    # ==================================================

    def total_unidades(self):

        existencias = np.array(
            [p.stock_actual for p in self._productos],
            dtype=object
        )

        return int(np.sum(existencias))

    # Calcular el total de unidades a reponer

    def total_reposicion(self):

        existencias = np.array(
            [p.stock_actual for p in self._productos],
            dtype=object
        )

        minimos = np.array(
            [p.stock_minimo for p in self._productos],
            dtype=object
        )

        cantidades = np.maximum(
            minimos - existencias,
            0
        )

        return int(np.sum(cantidades))

    # ==================================================
    # RESUMEN DEL INVENTARIO
    # ==================================================

    def generar_resumen(self):

        productos = self.productos

        return {
            "total_productos": len(productos),

            "total_unidades": self.total_unidades(),

            "stock_bajo": len(stock_bajo(productos)),

            "agotados": len(agotados(productos)),

            "stock_suficiente": len(
                stock_suficiente(productos)
            ),

            "requieren_reposicion": len(
                requieren_reposicion(productos)
            ),

            "unidades_reponer": self.total_reposicion(),

            "valor_total": valor_inventario(productos)
        }


# ==================================================
# FUNCIONES DE PRESENTACION
# ==================================================

# Los efectos visuales solo se usan cuando una persona maneja el programa.
# En las pruebas automatizadas (entrada redirigida) la salida queda en texto plano.
INTERACTIVO = sys.stdin.isatty() and sys.stdout.isatty()

if INTERACTIVO and os.name == "nt":
    os.system("")  # Activa los colores ANSI en la consola de Windows

ANCHO = 64

COLORES = {
    "titulo": "\033[1;36m",
    "ok": "\033[32m",
    "error": "\033[31m",
    "aviso": "\033[33m",
    "tenue": "\033[2m",
    "fin": "\033[0m"
}


def color(texto, tipo):
    if not INTERACTIVO:
        return texto
    return f"{COLORES[tipo]}{texto}{COLORES['fin']}"


def limpiar_pantalla():
    if INTERACTIVO:
        os.system("cls" if os.name == "nt" else "clear")


def pausar():
    if INTERACTIVO:
        input(color("\nPresione Enter para volver al menu...", "tenue"))


def titulo(texto):
    print()
    print(color("=" * ANCHO, "titulo"))
    print(color(texto.center(ANCHO), "titulo"))
    print(color("=" * ANCHO, "titulo"))


def mensaje_ok(texto):
    print(color(f"[OK] {texto}", "ok"))


def mensaje_error(texto):
    print(color(f"[X] {texto}", "error"))


def estado_producto(producto):
    if producto.stock_actual == 0:
        return "Agotado"
    if producto.stock_actual < producto.stock_minimo:
        return "Stock bajo"
    return "Suficiente"


def color_estado(estado):
    tipos = {"Agotado": "error", "Stock bajo": "aviso", "Suficiente": "ok"}
    return color(f"{estado:<11}", tipos[estado])


def mostrar_productos(productos):

    if not productos:

        print("No se encontraron productos.")
        return

    encabezado = (
        f"{'Codigo':<8}{'Producto':<18}{'Precio':>10}"
        f"{'Stock':>8}{'Minimo':>8}   {'Estado':<11}"
    )

    print(encabezado)
    print("-" * ANCHO)

    for producto in productos:

        precio = f"S/ {formatear_precio(producto.precio)}"

        print(
            f"{producto.codigo:<8}{producto.nombre[:17]:<18}{precio:>10}"
            f"{producto.stock_actual:>8}{producto.stock_minimo:>8}   "
            f"{color_estado(estado_producto(producto))}"
        )

    print("-" * ANCHO)
    print(f"Productos listados: {len(productos)}")


def mostrar_recomendaciones(productos):

    pendientes = requieren_reposicion(productos)

    titulo("RECOMENDACIONES DE REPOSICION")

    if not pendientes:

        mensaje_ok("No se requiere reposicion.")
        return

    print(f"{'Codigo':<8}{'Producto':<18}{'Stock':>8}{'Minimo':>8}{'A reponer':>12}")
    print("-" * ANCHO)

    for producto in pendientes:

        cantidad = cantidad_reposicion(producto)

        print(
            f"{producto.codigo:<8}{producto.nombre[:17]:<18}"
            f"{producto.stock_actual:>8}{producto.stock_minimo:>8}"
            f"{cantidad:>12}"
        )

    print("-" * ANCHO)

    total = sum(map(cantidad_reposicion, pendientes))

    print(f"{'Total de unidades a reponer:':<42}{total:>12}")


def mostrar_resumen(inventario):

    resumen = inventario.generar_resumen()

    titulo("RESUMEN DEL INVENTARIO")

    # Se conserva el formato "Etiqueta: valor" que verifica la prueba comparativa.
    filas = [
        ("Total de productos", resumen["total_productos"]),
        ("Total de unidades", resumen["total_unidades"]),
        ("Productos con stock bajo", resumen["stock_bajo"]),
        ("Productos agotados", resumen["agotados"]),
        ("Productos con stock suficiente", resumen["stock_suficiente"]),
        ("Productos que requieren reposicion", resumen["requieren_reposicion"]),
        ("Total de unidades a reponer", resumen["unidades_reponer"]),
    ]

    print("Inventario")
    for etiqueta, valor in filas[:2]:
        print(f"  {etiqueta}: {valor}")

    print("\nEstado de las existencias")
    for etiqueta, valor in filas[2:5]:
        print(f"  {etiqueta}: {valor}")

    print("\nReposicion")
    for etiqueta, valor in filas[5:]:
        print(f"  {etiqueta}: {valor}")

    print("-" * ANCHO)
    print(color(f"  Valor total: S/ {formatear_precio(resumen['valor_total'])}", "titulo"))


# ==================================================
# REGISTRO DESDE EL MENU
# ==================================================

def registrar_desde_menu(inventario):

    titulo("REGISTRAR PRODUCTO")

    codigo = input("Codigo (ejemplo P008): ")
    nombre = input("Nombre: ")
    precio_texto = input("Precio (ejemplo 4.50): ")
    stock_texto = input("Stock actual: ")
    minimo_texto = input("Stock minimo: ")

    try:

        producto = Producto(
            codigo,
            nombre,
            precio_centimos(precio_texto),
            int(stock_texto),
            int(minimo_texto)
        )

        inventario.registrar_producto(producto)

        mensaje_ok("Operacion realizada correctamente.")

    except (ValueError, OSError) as error:

        mensaje_error(f"Error: {error}")


# ==================================================
# ACTUALIZACION DESDE EL MENU
# ==================================================

def actualizar_desde_menu(inventario):

    titulo("ACTUALIZAR EXISTENCIAS")

    mostrar_productos(inventario.productos)

    print()
    codigo = input("Codigo del producto: ")

    print(color("Cantidad positiva: ingreso | Cantidad negativa: retiro", "tenue"))

    try:

        cantidad = int(input("Cantidad: "))

        inventario.actualizar_stock(codigo, cantidad)

        mensaje_ok("Operacion realizada correctamente.")

    except (ValueError, OSError) as error:

        mensaje_error(f"Error: {error}")


# ==================================================
# PROGRAMACION IMPERATIVA
# MENU PRINCIPAL
# ==================================================

def mostrar_menu():

    titulo("SISTEMA DE INVENTARIO - PYTHON")

    print("  CONSULTAS                         OPERACIONES")
    print("  1. Consultar productos            2. Registrar producto")
    print("  4. Productos con stock bajo       3. Actualizar existencias")
    print("  5. Productos agotados")
    print()
    print("  REPORTES")
    print("  6. Valor del inventario")
    print("  7. Recomendar reposicion")
    print("  8. Resumen del inventario")
    print()
    print("  0. Salir")


def menu(inventario):

    while True:

        limpiar_pantalla()

        mostrar_menu()

        opcion = input("\nSeleccione una opcion: ").strip()

        limpiar_pantalla()

        if opcion == "1":

            titulo("PRODUCTOS REGISTRADOS")

            mostrar_productos(inventario.productos)

        elif opcion == "2":

            registrar_desde_menu(inventario)

        elif opcion == "3":

            actualizar_desde_menu(inventario)

        elif opcion == "4":

            titulo("PRODUCTOS CON STOCK BAJO")

            mostrar_productos(
                stock_bajo(inventario.productos)
            )

        elif opcion == "5":

            titulo("PRODUCTOS AGOTADOS")

            mostrar_productos(
                agotados(inventario.productos)
            )

        elif opcion == "6":

            total = valor_inventario(
                inventario.productos
            )

            titulo("VALOR DEL INVENTARIO")

            print(color(f"Valor total: S/ {formatear_precio(total)}", "titulo"))

        elif opcion == "7":

            mostrar_recomendaciones(
                inventario.productos
            )

        elif opcion == "8":

            mostrar_resumen(inventario)

        elif opcion == "0":

            print("Programa finalizado.")

            break

        else:

            mensaje_error("Opcion invalida.")

        pausar()


# ==================================================
# FUNCION PRINCIPAL
# ==================================================

def main():

    inventario = Inventario(RUTA_ARCHIVO)

    try:

        inventario.cargar_productos()

    except (OSError, ValueError) as error:

        print(f"Error al cargar el archivo CSV: {error}")

        return

    menu(inventario)


if __name__ == "__main__":

    main()