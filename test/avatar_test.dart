import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:quick_pocket_expense/core/ui.dart';
import 'package:quick_pocket_expense/data/model.dart';
import 'package:quick_pocket_expense/data/store.dart';
import 'package:quick_pocket_expense/features/avatar.dart';
import 'package:quick_pocket_expense/main.dart' show Pocket;
import 'package:shared_preferences/shared_preferences.dart';

class MemoryDocument {
  final fields = <String, dynamic>{'displayName': 'Existing'};
  Future<void> update(Data data) async {
    expect(data.keys, ['avatarBase64']);
    final value = data['avatarBase64'];
    if (value is FieldValue) {
      fields.remove('avatarBase64');
    } else {
      fields['avatarBase64'] = value;
    }
  }
}

class Account extends Store {
  Account(String id, this.docs) : super(id, '', '');
  final Map<String, MemoryDocument> docs;
  @override
  Future<void> updateProfileFields(Data fields) => document.update(fields);
  MemoryDocument get document => docs.putIfAbsent(uid, MemoryDocument.new);
}

Uint8List photo(int red) => compressAvatar(
  img.encodePng(
    img.fill(
      img.Image(width: 32, height: 35),
      color: img.ColorRgb8(red, 20, 30),
    ),
  ),
);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });
  test(
    'square JPEG respects dimensions and byte cap, rejects invalid data',
    () {
      final source = img.Image(width: 700, height: 350);
      for (final pixel in source) {
        pixel.setRgb(
          pixel.x * 31 % 256,
          pixel.y * 71 % 256,
          pixel.x * pixel.y % 256,
        );
      }
      final bytes = compressAvatar(img.encodePng(source));
      expect(bytes.length, lessThanOrEqualTo(100000));
      final result = img.decodeJpg(bytes)!;
      expect([result.width, result.height], [256, 256]);
      expect(() => compressAvatar(Uint8List(4)), throwsA(anything));
    },
  );

  testWidgets('preview, save, reconnect, switch accounts, replace and remove', (
    tester,
  ) async {
    final docs = <String, MemoryDocument>{};
    var selected = photo(10);
    Future<void> show(String id) async {
      final account = Account(id, docs);
      await tester.pumpWidget(
        Pocket(
          Scaffold(
            body: Center(
              child: ProfileAvatar(
                account.document.fields['avatarBase64'],
                save: account.saveAvatar,
                pick: () async => selected,
              ),
            ),
          ),
          key: ValueKey(id),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    final camera = find.byIcon(Icons.camera_alt_rounded);
    final person = find.byIcon(Icons.person_rounded);
    final gallery = find.text('Choose from gallery');
    final save = find.text('Save');
    await show('a');
    expect(person, findsOneWidget);
    await tap(camera);
    await tap(gallery);
    expect(find.byType(Image), findsOneWidget);
    expect(docs['a']!.fields.containsKey('avatarBase64'), isFalse);
    await tap(save);
    expect(docs['a']!.fields['avatarBase64'], base64Encode(selected));
    await show('b');
    expect(person, findsOneWidget);
    await show('a');
    expect(find.byType(Image), findsOneWidget);
    selected = photo(220);
    await tap(camera);
    await tap(gallery);
    await tap(save);
    expect(docs['a']!.fields['avatarBase64'], base64Encode(selected));
    await show('a');
    await tap(camera);
    await tap(find.text('Remove picture'));
    await tap(save);
    await show('a');
    expect(person, findsOneWidget);
    for (final doc in docs.values) {
      expect(doc.fields, {'displayName': 'Existing'});
    }
  });
  testWidgets(
    'cancelled selection, bad image and failed upload keep editor safe',
    (tester) async {
      var count = 0;
      await tester.pumpWidget(
        Pocket(
          Scaffold(
            body: ProfileAvatar(
              null,
              pick: () async {
                if (++count == 1) return null;
                if (count == 2) throw const FormatException();
                return photo(100);
              },
              save: (_) async => throw StateError('offline'),
            ),
          ),
        ),
      );
      await tester.tap(find.byIcon(Icons.camera_alt_rounded));
      await tester.pumpAndSettle();
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text('Choose from gallery'));
        await tester.pumpAndSettle();
        if (i == 0) expect(find.byType(Image), findsNothing);
        if (i == 1) expect(find.textContaining('Cannot open'), findsOneWidget);
      }
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Save not confirmed'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsNothing);
    },
  );
}
