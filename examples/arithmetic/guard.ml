let fits a start len =
  0 <= start && 0 <= len && start + len <= Iarray.length a
