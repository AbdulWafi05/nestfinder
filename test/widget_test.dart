import "package:flutter_test/flutter_test.dart";

void main() {
  test("dummy: budget filter keeps listings <= RM500", () {
    final rents = [220, 350, 900];
    expect(rents.where((r) => r <= 500).length, 2);
  });
}
