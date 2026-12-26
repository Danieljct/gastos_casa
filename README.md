# Gastos Casa

App para Android y Windows para dividir los gastos de una casa. Cada gasto indica cuánto costó, con qué se pagó y para quién era, con foto opcional de la boleta. La app calcula cuánto debe poner cada persona para pagar cada tarjeta de crédito.

No usa servidores externos: los celulares comparten los datos en una memoria USB o SD conectada al router, por FTP. Fuera de casa se puede anotar igual, y los cambios se envían al volver al wifi.

## Cómo funciona

- **Período:** del día siguiente al cierre hasta el cierre (por defecto, del 26 al 25).
- **Gasto común:** partes iguales. Los pesos que sobran se asignan según el id del gasto, así todos los celulares calculan lo mismo.
- **Débito y efectivo:** no suman a ninguna tarjeta; aparecen como deudas entre personas, ya compensadas.
- **Persona extra (opcional):** alguien que almuerza en la casa pero no divide los gastos. Se le asigna un porcentaje de la comida, unidades (4 de 12 panes) o compras completas; lo adelanta quien después lo cobra.
- **Sincronización:** FTP no tiene bloqueos, así que ningún archivo se sobrescribe. Cada cambio es una revisión nueva, que se sube con nombre temporal y después se renombra.

```
gastos_casa/
  config/<rev>_<uid>.json
  gastos/<aaaa-mm>/<id>_<rev>_<uid>.json
  boletas/<aaaa-mm>/<id>_<uid>.jpg
```

En Windows se agrega un panel con gráficos: gasto por mes, cuánto corresponde a cada persona, medios de pago y gastos más grandes.

## Seguridad

FTP no cifra: úsalo solo dentro de tu red y con una clave que no uses en otro lugar. La app pide la clave en cada equipo y la guarda en el almacenamiento seguro de Android o Windows.

## Desarrollo

```
flutter pub get
flutter test
dart run tool/probar_ftp.dart   # prueba el FTP real en una carpeta aparte
flutter build apk --release
flutter build windows --release
flutter run -d windows -t tool/demo.dart   # datos inventados
```

Para firmar el APK, crea `android/key.properties` con `storeFile`, `keyAlias`, `storePassword` y `keyPassword`. Sin ese archivo se usa la firma de depuración. No lo subas a git.
