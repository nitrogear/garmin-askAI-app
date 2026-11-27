import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class AskAIApp extends Application.AppBase {

    private var _controller as AskController?;

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
    }

    function onStop(state as Dictionary?) as Void {
        if (_controller != null) {
            _controller.shutdown();
        }
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        var controller = new AskController();
        _controller = controller;
        var view = new AskView(controller);
        controller.setView(view);
        return [view, new AskDelegate(controller, view)];
    }

    // Settings changed in Garmin Connect app on the phone.
    function onSettingsChanged() as Void {
        WatchUi.requestUpdate();
    }
}
