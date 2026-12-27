import 'package:boardgame_companion/shared/store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  test('a memory store reads, writes and removes', () async {
    final store = MemoryStore({'a': '1'});
    expect(store.read('a'), '1');
    await store.write('b', '2');
    await store.remove('a');
    expect([store.read('a'), store.read('b')], [null, '2']);
  });

  test('opens the given store, or one in memory when it fails', () async {
    final given = MemoryStore({'a': '1'});
    expect(await Store.open(() async => given), same(given));
    final fallback = await Store.open(
      () async => throw PlatformException(code: 'broken'),
    );
    expect(fallback, isA<MemoryStore>());
    expect(fallback.read('a'), isNull);
  });

  test('tryWrite and tryRemove swallow a failure', () async {
    expect(await FullStore().tryWrite('a', '1'), isFalse);
    await FullStore().tryRemove('a');
    final store = MemoryStore();
    expect(await store.tryWrite('a', '1'), isTrue);
    expect(store.read('a'), '1');
    await store.tryRemove('a');
    expect(store.read('a'), isNull);
  });

  testWidgets('the scope hands the store down and notifies on change', (
    tester,
  ) async {
    final stores = <Store>[];
    Widget scoped(Store store) => StoreScope(
      store: store,
      child: Builder(
        builder: (context) {
          stores.add(StoreScope.of(context));
          return const SizedBox();
        },
      ),
    );
    final a = MemoryStore();
    final b = MemoryStore();
    await tester.pumpWidget(scoped(a));
    await tester.pumpWidget(scoped(a));
    await tester.pumpWidget(scoped(b));
    expect(stores.first, same(a));
    expect(stores.last, same(b));
  });
}
