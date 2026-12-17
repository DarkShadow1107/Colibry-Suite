import 'package:flutter_test/flutter_test.dart';
import 'package:zenith_pdf/core/pdf_navigation_policy.dart';

void main() {
  test('page navigation stops at both document boundaries', () {
    expect(
      PdfNavigationPolicy.pageForDelta(currentPage: 0, pageCount: 3, delta: -1),
      isNull,
    );
    expect(
      PdfNavigationPolicy.pageForDelta(currentPage: 1, pageCount: 3, delta: 1),
      2,
    );
    expect(
      PdfNavigationPolicy.pageForDelta(currentPage: 2, pageCount: 3, delta: 1),
      isNull,
    );
    expect(
      PdfNavigationPolicy.pageForDelta(currentPage: 0, pageCount: 0, delta: 1),
      isNull,
    );
  });

  test('back closes an open document before popping the route', () {
    expect(
      PdfNavigationPolicy.backAction(hasOpenDocument: true),
      PdfBackAction.closeDocument,
    );
    expect(
      PdfNavigationPolicy.backAction(hasOpenDocument: false),
      PdfBackAction.popRoute,
    );
  });
}
