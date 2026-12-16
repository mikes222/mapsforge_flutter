/// Native memory report without [system_info2] (that package breaks web JS compile
/// and is optional for this example's performance overlay).
class MemoryMgr {
  static MemoryMgr? _instance;

  MemoryMgr._();

  factory MemoryMgr() {
    if (_instance != null) return _instance!;
    _instance = MemoryMgr._();
    return _instance!;
  }

  MemoryStatistics createReport() => MemoryStatistics();
}

//////////////////////////////////////////////////////////////////////////////

class MemoryStatistics {
  int totalPhysicalMemory = 0;

  int freePhysicalMemory = 0;

  double freePhysicalPercent = 0;

  int totalVirtualMemory = 0;

  int freeVirtualMemory = 0;

  double freeVirtualPercent = 0;

  int usedVirtualMemory = 0;

  double usedVirtualMemoryPercent = 0;

  @override
  String toString() {
    return 'Memory stats not collected (system_info2 removed for web/android portability)';
  }
}
