import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../auth/data/usuario_model.dart';
import '../../../auth/providers/auth_provider.dart';
import '../../../../core/constants/roles.dart';
import '../../../../core/data/modulos_menu.dart';
import '../../../../core/utils/abrir_submodulo.dart';
import '../../../../core/utils/formato_moneda.dart';
import '../../../../core/utils/permisos_modulo.dart';
import '../../providers/resumen_ventas_provider.dart';
import '../widgets/dashboard_admin.dart';

// Solo el navegador de un celular (no la PC, no la app de escritorio): ahí
// es donde tiene sentido un atajo directo a "Nueva Venta" / "Nueva Compra" /
// "Buscar Producto" en el inicio, para no tener que pasar por el menú de
// módulos con la pantalla chica.
bool get _esWebMovil =>
    kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  void _manejarTap(
    BuildContext contextPantalla,
    WidgetRef ref,
    ModuloMenu modulo,
    UsuarioModel? usuario,
  ) {
    final disponibles = modulo.subModulos
        .where((s) => puedeVerSubModulo(usuario, s))
        .toList();
    if (disponibles.isEmpty) return;
    if (disponibles.length == 1) {
      abrirSubModulo(contextPantalla, ref, disponibles.first);
      return;
    }
    showModalBottomSheet(
      context: contextPantalla,
      isScrollControlled: true,
      constraints: BoxConstraints(maxHeight: MediaQuery.of(contextPantalla).size.height * 0.85),
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  modulo.titulo,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF0F1B3D),
                  ),
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                ...disponibles.map((sub) {
                  return ListTile(
                    leading: Icon(sub.icono, color: modulo.color),
                    title: Text(
                      sub.titulo,
                      style: GoogleFonts.poppins(fontSize: 14),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      abrirSubModulo(contextPantalla, ref, sub);
                    },
                  );
                }),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final usuario = authState.usuario;
    final esAdmin = usuario?.rol == Roles.administrador;

    final modulosVisibles = obtenerModulos().where((m) {
      return m.subModulos.any((s) => puedeVerSubModulo(usuario, s));
    }).toList();

    return Container(
      color: const Color(0xFFF2F3F7),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final esMovil = constraints.maxWidth < 640;
          return Padding(
            padding: EdgeInsets.all(esMovil ? 16 : 28),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hola, ${usuario?.nombreCompleto ?? ''}',
                    style: GoogleFonts.poppins(
                      fontSize: esMovil ? 20 : 24,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF0F1B3D),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Seleccioná una opción para comenzar',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (_esWebMovil) ...[
                    _accesosDirectos(context, ref),
                    const SizedBox(height: 20),
                  ],
                  _resumenVentas(ref, esMovil),
                  const SizedBox(height: 24),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: modulosVisibles.length,
                    gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: esMovil ? 180 : 270,
                      mainAxisSpacing: esMovil ? 14 : 20,
                      crossAxisSpacing: esMovil ? 14 : 20,
                      childAspectRatio: esMovil ? 0.92 : 1.15,
                    ),
                    itemBuilder: (context, index) {
                      final modulo = modulosVisibles[index];
                      return _tarjetaModulo(
                        context,
                        ref,
                        modulo,
                        usuario,
                        esMovil,
                      );
                    },
                  ),
                  // Dashboard "de un vistazo" -pedido explícito del dueño,
                  // movido abajo del menú y achicado porque estorbaba arriba-:
                  // solo el Administrador lo ve, el resto de roles sigue
                  // viendo Inicio igual que siempre.
                  if (esAdmin) ...[
                    const SizedBox(height: 24),
                    const DashboardAdmin(),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // Atajos de "Nueva Venta" / "Nueva Compra" / "Buscar Producto" para el
  // inicio en web móvil (ver _esWebMovil): cada uno abre directo la pestaña
  // correspondiente, sin pasar por el menú de módulos.
  Widget _accesosDirectos(BuildContext context, WidgetRef ref) {
    final atajos = [
      (
        titulo: 'Nueva Venta',
        icono: Icons.add_shopping_cart_outlined,
        color: const Color(0xFF22C55E),
        sub: SubModulo(
          titulo: 'Registrar Venta',
          icono: Icons.add_shopping_cart_outlined,
          moduleKey: 'ventas_registrar',
        ),
      ),
      (
        titulo: 'Nueva Compra',
        icono: Icons.add_box_outlined,
        color: const Color(0xFFF59E0B),
        sub: SubModulo(
          titulo: 'Registrar Compra',
          icono: Icons.add_box_outlined,
          moduleKey: 'compras_registrar',
        ),
      ),
      (
        titulo: 'Buscar Producto',
        icono: Icons.search_rounded,
        color: const Color(0xFF3B82F6),
        sub: SubModulo(
          titulo: 'Buscar Producto',
          icono: Icons.search_rounded,
          moduleKey: 'ventas_buscar_producto',
        ),
      ),
    ];

    return SizedBox(
      height: 86,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: atajos.length,
        separatorBuilder: (context, index) => const SizedBox(width: 12),
        itemBuilder: (itemContext, index) {
          final atajo = atajos[index];
          return _botonAtajo(
            context,
            ref,
            atajo.titulo,
            atajo.icono,
            atajo.color,
            atajo.sub,
          );
        },
      ),
    );
  }

  Widget _botonAtajo(
    BuildContext context,
    WidgetRef ref,
    String titulo,
    IconData icono,
    Color color,
    SubModulo sub,
  ) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => abrirSubModulo(context, ref, sub),
        child: Container(
          width: 96,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.10),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icono, color: color, size: 18),
              ),
              const SizedBox(height: 6),
              Text(
                titulo,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1A1A1A),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _resumenVentas(WidgetRef ref, bool esMovil) {
    final resumen = ref.watch(resumenVentasHomeProvider);

    return LayoutBuilder(
      builder: (context, constraints) {
        final apilado = esMovil || constraints.maxWidth < 480;
        final tarjetas = [
          _tarjetaResumenVenta(
            titulo: 'Venta de hoy',
            icono: Icons.today_rounded,
            colores: const [Color(0xFF0F1B3D), Color(0xFFE53935)],
            monto: resumen.whenOrNull(data: (r) => r.totalDia),
            subtitulo: resumen.whenOrNull(
              data: (r) =>
                  '${r.cantidadVentasDia} ${r.cantidadVentasDia == 1 ? 'venta' : 'ventas'}',
            ),
            cargando: resumen.isLoading,
          ),
          _tarjetaResumenVenta(
            titulo: 'Venta del mes',
            icono: Icons.calendar_month_rounded,
            colores: const [Color(0xFF1E3A5F), Color(0xFF2C5282)],
            monto: resumen.whenOrNull(data: (r) => r.totalMes),
            subtitulo: _nombreMesActual(),
            cargando: resumen.isLoading,
          ),
        ];

        if (apilado) {
          return Column(
            children: [tarjetas[0], const SizedBox(height: 12), tarjetas[1]],
          );
        }
        return Row(
          children: [
            Expanded(child: tarjetas[0]),
            const SizedBox(width: 16),
            Expanded(child: tarjetas[1]),
          ],
        );
      },
    );
  }

  String _nombreMesActual() {
    const meses = [
      'enero',
      'febrero',
      'marzo',
      'abril',
      'mayo',
      'junio',
      'julio',
      'agosto',
      'septiembre',
      'octubre',
      'noviembre',
      'diciembre',
    ];
    final ahora = DateTime.now();
    return 'de ${meses[ahora.month - 1]}';
  }

  Widget _tarjetaResumenVenta({
    required String titulo,
    required IconData icono,
    required List<Color> colores,
    required double? monto,
    required String? subtitulo,
    required bool cargando,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colores,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: colores.last.withOpacity(0.30),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icono, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  titulo,
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: Colors.white.withOpacity(0.85),
                  ),
                ),
                const SizedBox(height: 2),
                cargando
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          valueColor: AlwaysStoppedAnimation(Colors.white),
                        ),
                      )
                    : Text(
                        formatearMoneda(monto ?? 0),
                        style: GoogleFonts.poppins(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                if (!cargando && subtitulo != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitulo,
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      color: Colors.white.withOpacity(0.75),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tarjetaModulo(
    BuildContext context,
    WidgetRef ref,
    ModuloMenu modulo,
    UsuarioModel? usuario,
    bool esMovil,
  ) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _manejarTap(context, ref, modulo, usuario),
        child: Container(
          padding: EdgeInsets.all(esMovil ? 14 : 22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.10),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: esMovil ? 42 : 52,
                height: esMovil ? 42 : 52,
                decoration: BoxDecoration(
                  color: modulo.color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  modulo.icono,
                  color: modulo.color,
                  size: esMovil ? 20 : 26,
                ),
              ),
              SizedBox(height: esMovil ? 10 : 16),
              Text(
                modulo.titulo,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: esMovil ? 13 : 15.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1A1A1A),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${modulo.subModulos.where((s) => puedeVerSubModulo(usuario, s)).length} opciones',
                style: GoogleFonts.poppins(
                  fontSize: 10.5,
                  color: Colors.grey.shade500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
