import Toybox.Lang;
import Toybox.WatchUi;

// START / tap = record or stop; BACK = cancel or exit; UP/DOWN or swipe = scroll.
class AskDelegate extends WatchUi.BehaviorDelegate {

    private var _c as AskController;
    private var _view as AskView;

    function initialize(controller as AskController, view as AskView) {
        BehaviorDelegate.initialize();
        _c = controller;
        _view = view;
    }

    function onSelect() as Boolean {
        _c.onPrimary();
        return true;
    }

    function onBack() as Boolean {
        return _c.onBack();
    }

    function onNextPage() as Boolean {
        // Idle screen: DOWN = longer answers; otherwise scroll the text.
        return _c.stepLength(1) || _view.scroll(1);
    }

    function onPreviousPage() as Boolean {
        // Idle screen: UP = shorter answers; otherwise scroll the text.
        return _c.stepLength(-1) || _view.scroll(-1);
    }
}
