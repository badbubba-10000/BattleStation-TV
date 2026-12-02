/// UI-only draft guard shared by the Settings panel and its host navigation.
/// No theme values or account data are stored here.
class SettingsEditSession {
  Object? _panelOwner;
  bool Function()? _panelCanPop;
  bool get panelCanPop => _panelCanPop?.call() ?? false;
  void attachPanel(Object owner, bool Function() canPop) {
    _panelOwner = owner;
    _panelCanPop = canPop;
  }

  void detachPanel(Object owner) {
    if (identical(_panelOwner, owner)) {
      _panelOwner = null;
      _panelCanPop = null;
    }
  }

  Object? _owner;
  Future<bool> Function()? _leave;
  bool get hasGuard => _leave != null;
  void attach(Object owner, Future<bool> Function() leave) {
    _owner = owner;
    _leave = leave;
  }

  void detach(Object owner) {
    if (identical(_owner, owner)) {
      _owner = null;
      _leave = null;
    }
  }

  Future<bool> canLeave() async => await _leave?.call() ?? true;
}
