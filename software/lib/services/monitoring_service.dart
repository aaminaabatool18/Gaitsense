import '../models/monitoring_session.dart';

class MonitoringService {
  final List<MonitoringSession> _sessions = [];

  List<MonitoringSession> getSessions() {
    return List.unmodifiable(_sessions);
  }

  int get totalSessions {
    return _sessions.length;
  }

  int get totalMovementEvents {
    return _sessions.fold<int>(
      0,
      (total, session) => total + session.movementEventCount,
    );
  }

  Duration get totalMonitoringDuration {
    return _sessions.fold<Duration>(
      Duration.zero,
      (total, session) => total + session.duration,
    );
  }

  List<MonitoringSession> getRecentSessions({int limit = 3}) {
    return _sessions.take(limit).toList();
  }
}
