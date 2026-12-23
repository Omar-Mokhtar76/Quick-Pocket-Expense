import 'package:cloud_firestore/cloud_firestore.dart';

import 'model.dart';
import 'entry_tools.dart';

class Store {
  final String uid, email, name;
  Store(this.uid, this.email, this.name);
  DocumentReference<Data> get root =>
      FirebaseFirestore.instance.collection('users').doc(uid);
  Future<void> updateProfileFields(Data fields) => root.update(fields);
  Future<void> saveAvatar(String? encoded) =>
      updateProfileFields({'avatarBase64': encoded ?? FieldValue.delete()});
  CollectionReference<Data> get expenses => root.collection('expenses');
  Stream<Data> get profile => root.snapshots().asyncMap((s) async {
    if (!s.exists && !s.metadata.isFromCache) {
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final latest = await tx.get(root);
        if (!latest.exists) {
          tx.set(root, {
            'email': email,
            'displayName': name,
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
            'monthlyBudget': 0,
            'customCategories': <String>[],
          });
        }
      });
    }
    return s.data() ?? <String, dynamic>{};
  });
  Stream<List<Expense>> get records => expenses
      .orderBy('date', descending: true)
      .snapshots()
      .map((s) => s.docs.map((d) => Expense.read(d.id, d.data())).toList());
  Future<void> update(Data fields) => root.set({
    ...fields,
    'updatedAt': FieldValue.serverTimestamp(),
  }, SetOptions(merge: true));
  Future<void> importExpense(Expense expense) async {
    final ref = expenses.doc(expense.id);
    await FirebaseFirestore.instance.runTransaction((tx) async {
      if ((await tx.get(ref)).exists) throw const DuplicateImport();
      tx.set(ref, expense.data);
    });
  }

  Future<void> add(Expense expense) async {
    await expenses.doc(expense.id).set(expense.data);
  }

  // Updating an existing document preserves its creation time and cannot
  // recreate a transaction deleted from another device.
  Future<void> revise(Expense expense) =>
      expenses.doc(expense.id).update(expense.changes);

  Future<void> remove(String id) => expenses.doc(id).delete();
  String nextId() => expenses.doc().id;
}
