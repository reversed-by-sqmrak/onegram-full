import math
import time
from onegram.emulation.android_graphics_paint import Paint
from onegram.emulation.android_graphics_rect import RectF
from onegram.emulation.android_view import View
from onegram.jvm import java_class

@java_class('org.telegram.ui.Components.RadialProgressView')
class RadialProgressView(View):
    def __init__(self, context=None, resources_provider=None):
        View.__init__(self, context)
        self.resourcesProvider = resources_provider
        self._size = 28
        self._color = 4282549748
        self._paint = Paint(Paint.ANTI_ALIAS_FLAG)
        self._paint.setStyle(Paint.Style.STROKE)
        self._paint.setStrokeCap(Paint.Cap.ROUND)
        self._generation = 0
        self._epoch = time.monotonic()
        self.setWillNotDraw(False)

    def setSize(self, size):
        self._size = max(1, int(size))
        self.requestLayout()
        self.invalidate()

    def setProgressColor(self, color):
        self._color = int(color)
        self.invalidate()

    def onDraw(self, canvas):
        width = self.getWidth()
        height = self.getHeight()
        if width < 1 or height < 1:
            return
        size = min(self._size, width, height)
        stroke = max(1.0, size / 10.0)
        rect = RectF((width - size) / 2.0 + stroke, (height - size) / 2.0 + stroke, (width + size) / 2.0 - stroke, (height + size) / 2.0 - stroke)
        cycle = (time.monotonic() - self._epoch) % 1.4 / 1.4
        sweep = 45.0 + 240.0 * (0.5 - 0.5 * math.cos(2.0 * math.pi * cycle))
        paint = self._paint
        paint.setStrokeWidth(stroke)
        paint.setColor(self._color)
        canvas.drawArc(rect, 360.0 * cycle - 90.0, sweep, False, paint)

    def _tick(self, generation):
        if generation != self._generation or not self._attached or self.getVisibility() != View.VISIBLE:
            return
        self.invalidate()
        from onegram.native import native_views
        native_views.post((lambda: self._tick(generation)), 0.03333333333333333)

    def onAttachedToWindow(self):
        View.onAttachedToWindow(self)
        self._generation += 1
        self._tick(self._generation)

    def onDetachedFromWindow(self):
        self._generation += 1
        View.onDetachedFromWindow(self)

    def setVisibility(self, visibility):
        previous = self.getVisibility()
        View.setVisibility(self, visibility)
        if previous != View.VISIBLE and visibility == View.VISIBLE:
            if self._attached:
                self._generation += 1
                self._tick(self._generation)


