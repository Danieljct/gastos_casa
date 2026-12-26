import 'dart:convert';

import '../dominio/modelos.dart';
import 'almacen_remoto.dart';
import 'base_local.dart';
import 'boletas.dart';

/// Sube lo pendiente y baja lo que falta. Los archivos remotos nunca se
/// modifican, así que repetir una sincronización cortada es seguro.
class Sincronizador {
  const Sincronizador(this.base, this.boletas);
  final BaseLocal base;
  final Boletas boletas;

  Future<void> sincronizar(AlmacenRemoto remoto) async {
    await _subir(remoto);
    await _bajar(remoto);
  }

  Future<void> _subir(AlmacenRemoto remoto) async {
    // La foto va antes que su gasto: quien vea el gasto podrá abrirla.
    for (final nombre in await base.boletasPendientes()) {
      final f = boletas.archivo(nombre);
      if (await f.exists()) {
        await remoto.subir('boletas/$nombre', await f.readAsBytes());
      }
      await base.boletaSubida(nombre);
    }
    for (final a in await base.pendientes()) {
      await remoto.subir(a.ruta, utf8.encode(a.json));
      await base.marcarSubido(a.ruta);
    }
  }

  Future<void> _bajar(AlmacenRemoto remoto) async {
    final conocidas = await base.rutas();
    final carpetas = [
      'config',
      for (final m in await remoto.listar('gastos'))
        if (RegExp(r'^\d{4}-\d{2}$').hasMatch(m)) 'gastos/$m',
    ];
    for (final carpeta in carpetas) {
      for (final nombre in await remoto.listar(carpeta)) {
        final ruta = '$carpeta/$nombre';
        if (!nombre.endsWith('.json') || conocidas.contains(ruta)) continue;
        final datos = await remoto.bajar(ruta);
        try {
          final json = jsonDecode(utf8.decode(datos)) as Map<String, dynamic>;
          // Se exige que el contenido corresponda a su nombre.
          if (carpeta == 'config') {
            final c = Config.desdeJson(json);
            if (BaseLocal.rutaConfig(c) != ruta) continue;
            await base.guardarConfig(c, pendiente: false);
          } else {
            final g = Gasto.desdeJson(json);
            if (BaseLocal.rutaGasto(g) != ruta) continue;
            await base.guardarGasto(g, pendiente: false);
          }
        } on FormatException {
          continue; // Un archivo dañado no debe frenar a los demás.
        } on TypeError {
          continue;
        } on ArgumentError {
          continue;
        }
      }
    }
  }
}
