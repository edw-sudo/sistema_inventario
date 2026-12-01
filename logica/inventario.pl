:- use_module(library(csv)).
:- use_module(library(readutil)).
:- use_module(library(lists)).

:- dynamic producto/5.

% ==================================================
% CONFIGURACION
% ==================================================

ruta_archivo('datos/productos_prolog.csv').

% producto(Codigo, Nombre, Precio, Stock, Minimo).
% Los precios se representan en centimos.

% ==================================================
% REGLAS DEL NEGOCIO
% ==================================================

% Identificar productos con stock bajo

stock_bajo(Codigo, Nombre) :-
    producto(Codigo, Nombre, _, Stock, Minimo),
    Stock > 0,
    Stock < Minimo.

% Identificar productos agotados

agotado(Codigo, Nombre) :-
    producto(Codigo, Nombre, _, 0, _).

% Identificar productos con stock suficiente

stock_suficiente(Codigo, Nombre) :-
    producto(Codigo, Nombre, _, Stock, Minimo),
    Stock >= Minimo.

% Identificar productos que requieren reposicion

requiere_reposicion(Codigo, Nombre) :-
    producto(Codigo, Nombre, _, Stock, Minimo),
    Stock < Minimo.

% Calcular la cantidad necesaria para reponer

cantidad_reposicion(Codigo, Nombre, Cantidad) :-
    producto(Codigo, Nombre, _, Stock, Minimo),
    Stock < Minimo,
    Cantidad is Minimo - Stock.

% Calcular el valor individual de un producto

valor_producto(Codigo, Nombre, Valor) :-
    producto(Codigo, Nombre, Precio, Stock, _),
    Valor is Precio * Stock.

% Calcular el valor total del inventario

valor_inventario(Total) :-
    findall(Valor,
        valor_producto(_, _, Valor),
        Valores),
    sum_list(Valores, Total).

% Calcular el valor en soles

valor_inventario_soles(TotalSoles) :-
    valor_inventario(Total),
    TotalSoles is Total / 100.

% Calcular el total de unidades disponibles

total_unidades(Total) :-
    findall(Stock,
        producto(_, _, _, Stock, _),
        Existencias),
    sum_list(Existencias, Total).

% Calcular el total de productos

total_productos(Total) :-
    findall(Codigo,
        producto(Codigo, _, _, _, _),
        Codigos),
    length(Codigos, Total).

% Calcular el total de unidades a reponer

total_reposicion(Total) :-
    findall(Cantidad,
        cantidad_reposicion(_, _, Cantidad),
        Cantidades),
    sum_list(Cantidades, Total).

% ==================================================
% VALIDACION DE DATOS
% ==================================================

% Validar campos de texto

campo_valido(Texto) :-
    atom(Texto),
    normalize_space(atom(Limpio), Texto),
    Limpio \= '',
    atom_chars(Texto, Caracteres),
    \+ (
        member(Caracter, Caracteres),
        memberchk(Caracter, [',', '"', '\r', '\n'])
    ).

% Validar los datos del producto

producto_valido(Codigo, Nombre, Precio, Stock, Minimo) :-
    campo_valido(Codigo),
    campo_valido(Nombre),
    integer(Precio),
    Precio > 0,
    integer(Stock),
    Stock >= 0,
    integer(Minimo),
    Minimo > 0.

% Verificar si existe un producto

existe_producto(Codigo) :-
    producto(Codigo, _, _, _, _).

% ==================================================
% GESTION DE PRODUCTOS
% ==================================================

% Registrar un producto

registrar_producto(Codigo, Nombre, Precio, Stock, Minimo) :-
    producto_valido(Codigo, Nombre, Precio, Stock, Minimo),
    \+ existe_producto(Codigo),
    assertz(producto(Codigo, Nombre, Precio, Stock, Minimo)).

% Actualizar las existencias

actualizar_stock(Codigo, Cantidad) :-
    integer(Cantidad),
    producto(Codigo, Nombre, Precio, Stock, Minimo),
    NuevoStock is Stock + Cantidad,
    NuevoStock >= 0,
    retract(producto(Codigo, Nombre, Precio, Stock, Minimo)),
    assertz(producto(Codigo, Nombre, Precio, NuevoStock, Minimo)).

% ==================================================
% CONVERSION DE PRECIOS
% ==================================================

% Verificar que un caracter sea un digito

es_digito(Caracter) :-
    char_type(Caracter, digit).

% Validar una cadena numerica

solo_digitos(Texto) :-
    string_chars(Texto, Caracteres),
    Caracteres \= [],
    maplist(es_digito, Caracteres).

% Convertir soles a centimos

precio_centimos(Texto, Centimos) :-
    split_string(Texto, ".", "", Partes),
    convertir_precio(Partes, Centimos).

% Precio sin decimales

convertir_precio([Entero], Centimos) :-
    solo_digitos(Entero),
    number_string(Numero, Entero),
    Centimos is Numero * 100.

% Precio con uno o dos decimales

convertir_precio([Entero, Decimal], Centimos) :-
    solo_digitos(Entero),
    solo_digitos(Decimal),

    string_length(Decimal, Longitud),

    memberchk(Longitud, [1, 2]),

    number_string(ParteEntera, Entero),
    number_string(ParteDecimal, Decimal),

    Factor is 10^(2 - Longitud),

    Centimos is ParteEntera * 100 +
                ParteDecimal * Factor.

% Convertir centimos a precio decimal

formatear_precio(Centimos, Precio) :-
    Entero is Centimos // 100,
    Decimal is Centimos mod 100,
    format(atom(Precio),
        '~d.~|~`0t~d~2+',
        [Entero, Decimal]).

% ==================================================
% LECTURA DEL ARCHIVO CSV
% ==================================================

% Convertir una fila CSV en un producto

convertir_fila(
    row(Codigo, Nombre, Precio, StockTexto, MinimoTexto),
    producto(Codigo, Nombre, Centimos, Stock, Minimo)
) :-
    atom_string(Precio, PrecioCadena),
    precio_centimos(PrecioCadena, Centimos),

    atom_number(StockTexto, Stock),
    atom_number(MinimoTexto, Minimo),

    producto_valido(
        Codigo, Nombre, Centimos, Stock, Minimo
    ).

% Convertir todas las filas mediante recursividad

convertir_filas([], []).

convertir_filas([Fila|Resto], [Producto|Productos]) :-
    convertir_fila(Fila, Producto),
    convertir_filas(Resto, Productos).

% Verificar que los codigos sean unicos

codigos_unicos(Productos) :-
    findall(Codigo,
        member(producto(Codigo, _, _, _, _), Productos),
        Codigos),

    sort(Codigos, Unicos),

    length(Codigos, Total),
    length(Unicos, Total).

% Incorporar productos a la base de conocimiento

cargar_hechos([]).

cargar_hechos([Producto|Resto]) :-
    assertz(Producto),
    cargar_hechos(Resto).

% Cargar los productos desde el CSV

cargar_productos(Ruta) :-
    csv_read_file(Ruta, Filas, [
        functor(row),
        arity(5),
        convert(false)
    ]),

    Filas = [
        row(codigo, nombre, precio, stock_actual, stock_minimo)
        | Datos
    ],

    convertir_filas(Datos, Productos),
    codigos_unicos(Productos),

    retractall(producto(_, _, _, _, _)),
    cargar_hechos(Productos).

% ==================================================
% ALMACENAMIENTO PERMANENTE
% ==================================================

% Convertir un producto en una fila CSV

producto_fila(
    row(Codigo, Nombre, Precio, Stock, Minimo)
) :-
    producto(Codigo, Nombre, Centimos, Stock, Minimo),
    formatear_precio(Centimos, Precio).

% Guardar todos los productos

guardar_productos(Ruta) :-
    findall(Fila, producto_fila(Fila), Filas),

    Encabezado = row(
        codigo,
        nombre,
        precio,
        stock_actual,
        stock_minimo
    ),

    csv_write_file(Ruta, [Encabezado|Filas], []).

% Guardar automaticamente los cambios

guardar_cambios :-
    ruta_archivo(Ruta),
    guardar_productos(Ruta).

% Ejecutar una modificacion y guardar los cambios

ejecutar_cambio(Operacion) :-
    catch(
        transaction((
            once(Operacion),
            guardar_cambios
        )),
        Error,
        (
            print_message(error, Error),
            fail
        )
    ).

% ==================================================
% FUNCIONES DE PRESENTACION
% ==================================================

% Solicitar un dato al usuario

solicitar(Mensaje, Texto) :-
    write(Mensaje),
    flush_output,
    read_line_to_string(user_input, Texto).

% Convertir un texto en numero entero

leer_entero(Texto, Numero) :-
    catch(number_string(Numero, Texto), _, fail),
    integer(Numero).

% Mostrar un producto

mostrar_producto(
    producto(Codigo, Nombre, Precio, Stock, Minimo)
) :-
    formatear_precio(Precio, PrecioDecimal),

    format(
        '~a | ~a | S/ ~a | Stock: ~d | Minimo: ~d~n',
        [Codigo, Nombre, PrecioDecimal, Stock, Minimo]
    ).

% Mostrar una lista de productos

mostrar_productos([]) :-
    writeln('No se encontraron productos.').

mostrar_productos([Producto|Resto]) :-
    mostrar_producto(Producto),
    mostrar_resto(Resto).

% Recorrer la lista mediante recursividad

mostrar_resto([]).

mostrar_resto([Producto|Resto]) :-
    mostrar_producto(Producto),
    mostrar_resto(Resto).

% Consultar todos los productos

consultar_productos :-
    nl,
    writeln('PRODUCTOS REGISTRADOS'),

    findall(
        producto(Codigo, Nombre, Precio, Stock, Minimo),
        producto(Codigo, Nombre, Precio, Stock, Minimo),
        Lista
    ),

    mostrar_productos(Lista).

% Consultar productos con stock bajo

consultar_stock_bajo :-
    nl,
    writeln('PRODUCTOS CON STOCK BAJO'),

    findall(
        producto(Codigo, Nombre, Precio, Stock, Minimo),
        (
            stock_bajo(Codigo, Nombre),
            producto(Codigo, Nombre, Precio, Stock, Minimo)
        ),
        Lista
    ),

    mostrar_productos(Lista).

% Consultar productos agotados

consultar_agotados :-
    nl,
    writeln('PRODUCTOS AGOTADOS'),

    findall(
        producto(Codigo, Nombre, Precio, Stock, Minimo),
        (
            agotado(Codigo, Nombre),
            producto(Codigo, Nombre, Precio, Stock, Minimo)
        ),
        Lista
    ),

    mostrar_productos(Lista).

% Mostrar el valor del inventario

mostrar_valor_inventario :-
    valor_inventario(Total),
    formatear_precio(Total, Precio),
    format('~nValor total: S/ ~a~n', [Precio]).

% ==================================================
% RECOMENDACIONES DE REPOSICION
% ==================================================

mostrar_recomendaciones :-
    nl,
    writeln('RECOMENDACIONES DE REPOSICION'),

    findall(
        Nombre-Cantidad,
        cantidad_reposicion(_, Nombre, Cantidad),
        Lista
    ),

    (
        Lista = [] ->
            writeln('No se requiere reposicion.')
        ;
            mostrar_reposiciones(Lista)
    ).

% Mostrar recomendaciones mediante recursividad

mostrar_reposiciones([]).

mostrar_reposiciones([Nombre-Cantidad|Resto]) :-
    format('~a: ~d unidades~n', [Nombre, Cantidad]),
    mostrar_reposiciones(Resto).

% ==================================================
% RESUMEN DEL INVENTARIO
% ==================================================

mostrar_resumen :-
    total_productos(Productos),
    total_unidades(Unidades),

    findall(Codigo,
        stock_bajo(Codigo, _),
        ListaBajo),

    findall(Codigo,
        agotado(Codigo, _),
        ListaAgotados),

    findall(Codigo,
        stock_suficiente(Codigo, _),
        ListaSuficiente),

    findall(Codigo,
        requiere_reposicion(Codigo, _),
        ListaReposicion),

    length(ListaBajo, Bajo),
    length(ListaAgotados, Agotados),
    length(ListaSuficiente, Suficiente),
    length(ListaReposicion, Reposicion),

    total_reposicion(UnidadesReponer),

    valor_inventario(Valor),
    formatear_precio(Valor, Precio),

    nl,
    writeln('========================================'),
    writeln('         RESUMEN DEL INVENTARIO'),
    writeln('========================================'),

    format('Total de productos: ~d~n', [Productos]),
    format('Total de unidades: ~d~n', [Unidades]),
    format('Productos con stock bajo: ~d~n', [Bajo]),
    format('Productos agotados: ~d~n', [Agotados]),
    format('Productos con stock suficiente: ~d~n',
        [Suficiente]),
    format('Productos que requieren reposicion: ~d~n',
        [Reposicion]),
    format('Total de unidades a reponer: ~d~n',
        [UnidadesReponer]),
    format('Valor total: S/ ~a~n', [Precio]).

% ==================================================
% REGISTRO DESDE EL MENU
% ==================================================

registrar_desde_menu :-
    nl,
    writeln('REGISTRAR PRODUCTO'),

    solicitar('Codigo: ', CodigoTexto),
    solicitar('Nombre: ', NombreTexto),
    solicitar('Precio (ejemplo 4.50): ', PrecioTexto),
    solicitar('Stock actual: ', StockTexto),
    solicitar('Stock minimo: ', MinimoTexto),

    (
        atom_string(Codigo, CodigoTexto),
        atom_string(Nombre, NombreTexto),
        precio_centimos(PrecioTexto, Precio),
        leer_entero(StockTexto, Stock),
        leer_entero(MinimoTexto, Minimo),

        producto_valido(
            Codigo, Nombre, Precio, Stock, Minimo
        )
    ->
        registrar_validado(
            Codigo, Nombre, Precio, Stock, Minimo
        )
    ;
        writeln('Datos ingresados invalidos.')
    ).

registrar_validado(Codigo, Nombre, Precio, Stock, Minimo) :-
    (
        existe_producto(Codigo) ->
            writeln('Error: El codigo ya existe')

        ; ejecutar_cambio(
            registrar_producto(
                Codigo, Nombre, Precio, Stock, Minimo
            )
        ) ->
            writeln('Operacion realizada correctamente.')

        ;
            writeln('Error al registrar o guardar el producto.')
    ).

% ==================================================
% ACTUALIZACION DESDE EL MENU
% ==================================================

actualizar_desde_menu :-
    nl,
    writeln('ACTUALIZAR EXISTENCIAS'),

    solicitar('Codigo del producto: ', CodigoTexto),

    writeln('Cantidad positiva: ingreso.'),
    writeln('Cantidad negativa: retiro.'),

    solicitar('Cantidad: ', CantidadTexto),

    (
        atom_string(Codigo, CodigoTexto),
        leer_entero(CantidadTexto, Cantidad)
    ->
        actualizar_validado(Codigo, Cantidad)
    ;
        writeln('Cantidad invalida.')
    ).

actualizar_validado(Codigo, Cantidad) :-
    (
        \+ existe_producto(Codigo) ->
            writeln('Error: Producto no encontrado')

        ; producto(Codigo, _, _, Stock, _),
          Stock + Cantidad < 0 ->
            writeln('Error: Stock insuficiente')

        ; ejecutar_cambio(
            actualizar_stock(Codigo, Cantidad)
        ) ->
            writeln('Operacion realizada correctamente.')

        ;
            writeln('Error al actualizar o guardar el producto.')
    ).

% ==================================================
% MENU PRINCIPAL
% ==================================================

mostrar_menu :-
    nl,
    writeln('========================================'),
    writeln('    SISTEMA DE INVENTARIO - PROLOG'),
    writeln('========================================'),

    writeln('1. Consultar productos'),
    writeln('2. Registrar producto'),
    writeln('3. Actualizar existencias'),
    writeln('4. Consultar productos con stock bajo'),
    writeln('5. Consultar productos agotados'),
    writeln('6. Calcular valor del inventario'),
    writeln('7. Recomendar reposicion'),
    writeln('8. Mostrar resumen del inventario'),
    writeln('0. Salir'),
    nl.

% Asociar las opciones con los predicados

opcion_menu("1") :- consultar_productos.
opcion_menu("2") :- registrar_desde_menu.
opcion_menu("3") :- actualizar_desde_menu.
opcion_menu("4") :- consultar_stock_bajo.
opcion_menu("5") :- consultar_agotados.
opcion_menu("6") :- mostrar_valor_inventario.
opcion_menu("7") :- mostrar_recomendaciones.
opcion_menu("8") :- mostrar_resumen.

% Ejecutar el menu mediante recursividad

menu :-
    mostrar_menu,

    solicitar('Seleccione una opcion: ', Opcion),

    (
        Opcion == "0" ->
            writeln('Programa finalizado.')

        ; Opcion == end_of_file ->
            writeln('Programa finalizado.')

        ;
            (
                once(opcion_menu(Opcion)) ->
                    true
                ;
                    writeln('Opcion invalida.')
            ),

            menu
    ).

% ==================================================
% PREDICADO PRINCIPAL
% ==================================================

main :-
    ruta_archivo(Ruta),

    (
        catch(
            cargar_productos(Ruta),
            Error,
            (
                print_message(error, Error),
                fail
            )
        )
    ->
        menu
    ;
        writeln('Error al leer o validar el archivo CSV.')
    ).