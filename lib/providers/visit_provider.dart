import 'package:flutter/material.dart';

class VisitProvider with ChangeNotifier {
  int? _visitId;
  int? _custId;

  int? get visitId => _visitId;
  int? get custId => _custId;

  void setVisitData(int? visitId, int? custId) {
    _visitId = visitId;
    _custId = custId;
    notifyListeners();
  }

  void clearVisitData() {
    _visitId = null;
    _custId = null;
    notifyListeners();
  }
}
