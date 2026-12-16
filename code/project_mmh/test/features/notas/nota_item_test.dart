import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/notas/domain/nota_item.dart';

void main() {
  _idTests();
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
