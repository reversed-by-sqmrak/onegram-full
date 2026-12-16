import datetime
import time
from onegram.emulation.android_widget import (EditText, LinearLayout, TextView)
from onegram.jvm import (JavaObject, java_class, java_interface)

def _dp(value):
    from onegram.emulation.telegram_messenger import AndroidUtilities
    return AndroidUtilities.dp(value)

@java_class('org.telegram.ui.Components.AlertsCreator')
class AlertsCreator(JavaObject):
    @staticmethod
    def createScheduleDatePickerDialog(context, *args):
        from onegram.emulation.android_app import _call
        from onegram.emulation.telegram_alert import AlertDialog
        from onegram.emulation.telegram_theme import color_by_name
        delegate = next((arg for arg in args if hasattr(arg, 'didSelectDate')), None)
        if delegate is None:
            from onegram.emulation.java_lang import IllegalArgumentException
            raise IllegalArgumentException('ScheduleDatePickerDelegate is required')
        now = datetime.datetime.now() + datetime.timedelta(minutes=5)
        root = LinearLayout(context)
        root.setOrientation(LinearLayout.VERTICAL)
        root.setPadding(_dp(20), _dp(8), _dp(20), 0)
        field = EditText(context)
        field.setText(now.strftime('%Y-%m-%d %H:%M'))
        field.setSingleLine(True)
        root.addView(field, LinearLayout.LayoutParams(-1, _dp(52)))
        error = TextView(context)
        error.setTextSize(1, 13)
        error.setTextColor(color_by_name('text_RedRegular'))
        root.addView(error, LinearLayout.LayoutParams(-1, -2))
        from onegram.emulation.telegram_messenger import LocaleController
        dialog = AlertDialog.Builder(context).setTitle(LocaleController.getString('ScheduleMessage')).setView(root).create()
        dialog.setDismissDialogByButtons(False)
        def accept(which_dialog, which):
            try:
                value = datetime.datetime.strptime(str(field.getText()).strip(), '%Y-%m-%d %H:%M')
                timestamp = int(value.timestamp())
                if timestamp <= time.time():
                    raise ValueError
            except ValueError:
                error.setText(LocaleController.getString('BoostingSelectDateTime'))
                return
            _call(delegate, 'didSelectDate', False, timestamp)
            dialog.dismiss()

        dialog.setPositiveButton(LocaleController.getString('Schedule'), accept)
        dialog.setNegativeButton(LocaleController.getString('Cancel'), (lambda ignored, which: dialog.dismiss()))
        dialog.show()
        return dialog


@java_interface('org.telegram.ui.Components.AlertsCreator$ScheduleDatePickerDelegate')
class ScheduleDatePickerDelegate(JavaObject):
    def didSelectDate(self, notify, schedule_date):
        raise NotImplementedError


