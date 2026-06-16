mixin PaginationMixin {
  int _page = 1;
  int _pageSize = 20;
  bool _hasMore = true;

  int get page => _page;
  int get pageSize => _pageSize;
  bool get hasMore => _hasMore;

  void resetPagination({int pageSize = 20}) {
    _page = 1;
    _pageSize = pageSize;
    _hasMore = true;
  }

  void nextPage() {
    _page += 1;
  }

  void setHasMore(bool value) {
    _hasMore = value;
  }
}
