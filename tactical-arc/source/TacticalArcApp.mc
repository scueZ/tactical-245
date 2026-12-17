import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class TacticalArcApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
    }

    function onStop(state as Dictionary?) as Void {
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [new TacticalArcView()];
    }
}

function getApp() as TacticalArcApp {
    return Application.getApp() as TacticalArcApp;
}
