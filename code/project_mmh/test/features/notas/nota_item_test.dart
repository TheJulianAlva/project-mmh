import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/notas/domain/nota_item.dart';

void main() {
  _idTests();
  _ofertasTests();
  test('NotaItem round-trip preserva precio_unitario', () {
    const item = NotaItem(
      nombre: 'Guantes',
      cantidad: 2,
      unidad: 'caja',
      precioUnitario: 45.5,
    );
    final json = item.toJson();
    expect(json['precio_unitario'], 45.5);
    expect(NotaItem.fromJson(json), item);
  });

  test('NotaItem sin precio ni unidad', () {
    const item = NotaItem(nombre: 'Resina', cantidad: 1);
    expect(NotaItem.fromJson(item.toJson()), item);
  });
}

void _idTests() {
  group('id estable', () {
    test('un ítem con id lo conserva en JSON y uno sin id sigue leyéndose', () {
      const con = NotaItem(id: 'abc', nombre: 'Guantes', cantidad: 1);
      expect(con.toJson()['id'], 'abc');
      expect(NotaItem.fromJson(con.toJson()), con);

      final sin = NotaItem.fromJson({'nombre': 'Resina', 'cantidad': 1});
      expect(sin.id, isNull);
    });

    test('withNewId genera ids distintos', () {
      final a = NotaItem.withNewId(nombre: 'A', cantidad: 1);
      final b = NotaItem.withNewId(nombre: 'A', cantidad: 1);
      expect(a.id, isNotEmpty);
      expect(a.id, isNot(b.id));
    });

    test('normalizeItemName recorta, baja a minúsculas y colapsa espacios', () {
      expect(normalizeItemName('  Resina   A2 '), 'resina a2');
      expect(normalizeItemName('GUANTES'), 'guantes');
    });
  });
}

void _ofertasTests() {
  group('ofertas', () {
    test('solo con precioUnitario hay una oferta principal', () {
      const i = NotaItem(nombre: 'R', cantidad: 3, precioUnitario: 150);
      expect(i.ofertas.length, 1);
      expect(i.ofertas.single.id, kOfertaPrincipal);
      expect(i.ofertas.single.unitario, 150);
      expect(i.masBarata!.unitario, 150);
    });

    test('precio total se divide entre la cantidad y se recalcula', () {
      const i = NotaItem(nombre: 'R', cantidad: 3, precioTotal: 360);
      expect(i.unitPrice, 120);
      expect(i.copyWith(cantidad: 4).unitPrice, 90);
    });

    test('alternativas por total y por unidad dan su unitario', () {
      const i = NotaItem(
        nombre: 'R',
        cantidad: 3,
        precioUnitario: 150,
        alternativas: [
          OfertaPrecio(id: 'a', etiqueta: 'Genérica', precio: 360, porTotal: true),
          OfertaPrecio(id: 'b', precio: 140),
        ],
      );
      expect(i.ofertas.map((o) => o.unitario), [150, 120, 140]);
      expect(i.masBarata!.id, 'a');
    });

    test('alternativas sin precio principal cuentan', () {
      const i = NotaItem(
        nombre: 'R',
        cantidad: 2,
        alternativas: [OfertaPrecio(id: 'a', precio: 80)],
      );
      expect(i.ofertas.single.id, 'a');
    });

    test('sin precios no hay ofertas', () {
      const i = NotaItem(nombre: 'R', cantidad: 1);
      expect(i.ofertas, isEmpty);
      expect(i.masBarata, isNull);
    });

    test('JSON anterior se lee igual y las alternativas hacen ida y vuelta', () {
      final viejo = NotaItem.fromJson({
        'nombre': 'R',
        'cantidad': 1,
        'precio_unitario': 10.0,
      });
      expect(viejo.alternativas, isEmpty);
      const i = NotaItem(
        nombre: 'R',
        cantidad: 2,
        precioTotal: 50,
        etiquetaPrecio: '3M',
        alternativas: [OfertaPrecio(id: 'a', etiqueta: 'G', precio: 5)],
      );
      expect(NotaItem.fromJson(i.toJson()), i);
    });
  });
}
