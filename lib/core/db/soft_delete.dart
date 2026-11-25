/// Soft delete: row mitti nahi, sirf `deleted_at` set hota hai (asal waqt
/// database trigger lagata hai). Reads mein `.isFilter('deleted_at', null)`.
Map<String, dynamic> softDeleted() =>
    {'deleted_at': DateTime.now().toUtc().toIso8601String()};
