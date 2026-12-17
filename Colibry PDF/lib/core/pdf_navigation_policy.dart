enum PdfBackAction { closeDocument, popRoute }

class PdfNavigationPolicy {
  const PdfNavigationPolicy._();

  static PdfBackAction backAction({required bool hasOpenDocument}) {
    return hasOpenDocument
        ? PdfBackAction.closeDocument
        : PdfBackAction.popRoute;
  }

  static int? pageForDelta({
    required int currentPage,
    required int pageCount,
    required int delta,
  }) {
    if (pageCount <= 0 || delta == 0) return null;
    final target = currentPage + delta;
    if (target < 0 || target >= pageCount || target == currentPage) {
      return null;
    }
    return target;
  }
}
