import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class Tactical245App extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
    }

    function onStop(state as Dictionary?) as Void {
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [new Tactical245View()];
    }
}

function getApp() as Tactical245App {
    return Application.getApp() as Tactical245App;
}
