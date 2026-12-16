#import "TGVoiceChatMicrophoneView.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

@interface TGVoiceChatMicrophoneView () {
    bool _hasState;
    bool _muted;
    UIColor *_color;
    bool _previousMuted;
    UIColor *_previousColor;
    CFAbsoluteTime _transitionStart;
    NSTimer *_timer;
}

@end

static void TGVoiceChatDrawPath(CGContextRef context, const char *pathString)
{
    const char *cursor = pathString;
    char command = 0;
    int parameterCount = 0;
    int required = 0;
    CGFloat parameters[6] = {0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f};

    while (*cursor != '\0')
    {
        unsigned char c = (unsigned char)*cursor;
        if (c <= 0x20)
        {
            if (c == '\0')
                break;
            cursor++;
            continue;
        }
        if (c == ',')
        {
            cursor++;
            continue;
        }
        if (c >= 'A' && c <= 'Z')
        {
            command = (char)c;
            cursor++;
            parameterCount = 0;
            required = 0;
            if (command == 'M' || command == 'L')
                required = 2;
            else if (command == 'C')
                required = 6;
            else if (command == 'Z')
            {
                CGContextClosePath(context);
                required = 0;
            }
            continue;
        }

        char *end = NULL;
        CGFloat value = (CGFloat)strtod(cursor, &end);
        if (end == cursor)
        {
            cursor++;
            continue;
        }
        cursor = end;

        if (required == 0)
            continue;

        parameters[parameterCount++] = value;
        if (parameterCount == required)
        {
            if (command == 'M')
            {
                CGContextMoveToPoint(context, parameters[0], parameters[1]);
                command = 'L';
            }
            else if (command == 'L')
            {
                CGContextAddLineToPoint(context, parameters[0], parameters[1]);
            }
            else if (command == 'C')
            {
                CGContextAddCurveToPoint(context, parameters[0], parameters[1], parameters[2], parameters[3], parameters[4], parameters[5]);
            }
            parameterCount = 0;
            required = (command == 'M' || command == 'L') ? 2 : (command == 'C' ? 6 : 0);
        }
    }
}

@implementation TGVoiceChatMicrophoneView

- (instancetype)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self != nil)
    {
        self.opaque = false;
        self.backgroundColor = [UIColor clearColor];
        self.userInteractionEnabled = false;
        self.contentMode = UIViewContentModeRedraw;
        _color = [UIColor blackColor];
    }
    return self;
}

- (void)dealloc
{
    [_timer invalidate];
}

- (void)setMuted:(bool)muted color:(UIColor *)color animated:(bool)animated
{
    if (!_hasState)
    {
        _hasState = true;
        animated = false;
    }
    if (_muted == muted && [_color isEqual:color])
        return;

    _previousMuted = _muted;
    _previousColor = _color;
    _muted = muted;
    _color = color;

    [_timer invalidate];
    _timer = nil;

    if (animated)
    {
        _transitionStart = CFAbsoluteTimeGetCurrent();
        _timer = [TGTimerTarget scheduledMainThreadTimerWithTarget:self action:@selector(timerEvent) interval:1.0 / 30.0 repeat:true runLoopModes:NSRunLoopCommonModes];
    }
    else
    {
        _transitionStart = 0.0;
    }
    [self setNeedsDisplay];
}

- (void)timerEvent
{
    if (CFAbsoluteTimeGetCurrent() - _transitionStart >= 0.18)
    {
        [_timer invalidate];
        _timer = nil;
        _transitionStart = 0.0;
    }
    [self setNeedsDisplay];
}

- (void)drawRect:(CGRect)rect
{
    (void)rect;

    CGContextRef context = UIGraphicsGetCurrentContext();
    CGSize size = self.bounds.size;
    float width = (float)size.width;
    float pixel = (float)TGScreenPixel;

    bool muted = _muted;
    UIColor *color = _color;
    float progress = muted ? 1.0f : 0.0f;
    bool transitioning = false;
    float transition = 0.0f;

    if (_transitionStart > DBL_EPSILON)
    {
        CFAbsoluteTime current = CFAbsoluteTimeGetCurrent();
        transition = (float)((current - _transitionStart) / 0.18);
        if (transition < 0.0f)
            transition = 0.0f;
        if (transition > 1.0f)
            transition = 1.0f;

        if (_previousMuted != _muted)
        {
            transitioning = true;
            progress = _muted ? transition : 1.0f - transition;
        }

        if (_previousColor != nil && ![_previousColor isEqual:_color])
        {
            const CGFloat *previousComponents = CGColorGetComponents(_previousColor.CGColor);
            const CGFloat *currentComponents = CGColorGetComponents(_color.CGColor);
            size_t previousCount = CGColorGetNumberOfComponents(_previousColor.CGColor);
            size_t currentCount = CGColorGetNumberOfComponents(_color.CGColor);
            CGFloat previous[4] = {0.0f, 0.0f, 0.0f, 0.0f};
            CGFloat current[4] = {0.0f, 0.0f, 0.0f, 0.0f};
            if (previousCount == 2)
            {
                previous[0] = previousComponents[0];
                previous[1] = previousComponents[0];
                previous[2] = previousComponents[0];
                previous[3] = previousComponents[1];
            }
            else if (previousCount == 4)
            {
                previous[0] = previousComponents[0];
                previous[1] = previousComponents[1];
                previous[2] = previousComponents[2];
                previous[3] = previousComponents[3];
            }
            if (currentCount == 2)
            {
                current[0] = currentComponents[0];
                current[1] = currentComponents[0];
                current[2] = currentComponents[0];
                current[3] = currentComponents[1];
            }
            else if (currentCount == 4)
            {
                current[0] = currentComponents[0];
                current[1] = currentComponents[1];
                current[2] = currentComponents[2];
                current[3] = currentComponents[3];
            }
            color = [UIColor colorWithRed:previous[0] + (current[0] - previous[0]) * transition
                                    green:previous[1] + (current[1] - previous[1]) * transition
                                     blue:previous[2] + (current[2] - previous[2]) * transition
                                    alpha:previous[3] + (current[3] - previous[3]) * transition];
        }
    }

    CGContextSetFillColorWithColor(context, color.CGColor);

    float lineWidth = pixel + 1.0f;
    float xWidth = 1.0f;
    if (width > 36.0f)
    {
        CGContextScaleCTM(context, 2.0f, 2.0f);
        if (width < 30.0f)
            xWidth = lineWidth;
    }
    else if (width < 30.0f)
    {
        xWidth = 1.0f;
    }

    if (width < 30.0f)
    {
        CGContextTranslateCTM(context, 4.0f, 3.0f);
        CGContextBeginPath(context);
        TGVoiceChatDrawPath(context, "M14,8.335 C14.36727,8.335 14.665,8.632731 14.665,9 C14.665,11.903515 12.48064,14.296846 9.665603,14.626311 L9.665,16 C9.665,16.367269 9.367269,16.665 9,16.665 C8.666119,16.665 8.389708,16.418942 8.34221,16.098269 L8.335,16 L8.3354,14.626428 C5.519879,14.297415 3.335,11.90386 3.335,9 C3.335,8.632731 3.632731,8.335 4,8.335 C4.367269,8.335 4.665,8.632731 4.665,9 C4.665,11.394154 6.605846,13.335 9,13.335 C11.39415,13.335 13.335,11.394154 13.335,9 C13.335,8.632731 13.63273,8.335 14,8.335 Z");
        CGContextFillPath(context);
        CGContextBeginPath(context);
        TGVoiceChatDrawPath(context, "M9,2.5 C10.38071,2.5 11.5,3.61929 11.5,5 L11.5,9 C11.5,10.380712 10.38071,11.5 9,11.5 C7.619288,11.5 6.5,10.380712 6.5,9 L6.5,5 C6.5,3.61929 7.619288,2.5 9,2.5 Z");
        CGContextFillPath(context);
        CGContextTranslateCTM(context, -4.0f, -3.0f);
    }
    else
    {
        CGContextTranslateCTM(context, 17.0f, 18.0f);
        CGContextBeginPath(context);
        TGVoiceChatDrawPath(context, "M-0.004,-9.864 C2.296,-9.864 4.166,-8.054 4.256,-5.774 C4.256,-5.774 4.266,-5.604 4.266,-5.604 C4.266,-5.604 4.266,-0.804 4.266,-0.804 C4.266,1.556 2.356,3.466 -0.004,3.466 C-2.294,3.466 -4.164,1.646 -4.264,-0.624 C-4.264,-0.624 -4.264,-0.804 -4.264,-0.804 C-4.264,-0.804 -4.264,-5.604 -4.264,-5.604 C-4.264,-7.954 -2.354,-9.864 -0.004,-9.864 Z");
        CGContextFillPath(context);
        CGContextSetBlendMode(context, kCGBlendModeClear);
        CGContextBeginPath(context);
        TGVoiceChatDrawPath(context, "M0.004,-8.536 C-1.566,-8.536 -2.846,-7.306 -2.936,-5.756 C-2.936,-5.756 -2.936,-5.596 -2.936,-5.596 C-2.936,-5.596 -2.936,-0.796 -2.936,-0.796 C-2.936,0.824 -1.626,2.134 0.004,2.134 C1.574,2.134 2.854,0.904 2.934,-0.646 C2.934,-0.646 2.934,-0.796 2.934,-0.796 C2.934,-0.796 2.934,-5.596 2.934,-5.596 C2.934,-7.226 1.624,-8.536 0.004,-8.536 Z");
        CGContextFillPath(context);
        CGContextSetBlendMode(context, kCGBlendModeNormal);
        CGContextBeginPath(context);
        TGVoiceChatDrawPath(context, "M6.796,-1.464 C7.166,-1.464 7.466,-1.164 7.466,-0.804 C7.466,3.096 4.476,6.296 0.666,6.636 C0.666,6.636 0.666,9.196 0.666,9.196 C0.666,9.566 0.366,9.866 -0.004,9.866 C-0.334,9.866 -0.614,9.606 -0.654,9.286 C-0.654,9.286 -0.664,9.196 -0.664,9.196 C-0.664,9.196 -0.664,6.636 -0.664,6.636 C-4.474,6.296 -7.464,3.096 -7.464,-0.804 C-7.464,-1.164 -7.164,-1.464 -6.804,-1.464 C-6.434,-1.464 -6.134,-1.164 -6.134,-0.804 C-6.134,2.586 -3.384,5.336 -0.004,5.336 C3.386,5.336 6.136,2.586 6.136,-0.804 C6.136,-1.164 6.436,-1.464 6.796,-1.464 Z");
        CGContextFillPath(context);
        CGContextTranslateCTM(context, -18.0f, -18.0f);
    }

    if (progress > 0.0f)
    {
        CGPoint base;
        CGPoint second;
        float length;
        if (width >= 30.0f)
        {
            base = CGPointMake(10.0f - pixel, 10.0f - pixel);
            second = CGPointMake(9.0f, 9.0f);
            length = 17.0f;
        }
        else
        {
            base = CGPointMake(4.0f + pixel, 4.0f + pixel);
            second = CGPointMake(5.0f + pixel, 5.0f + pixel);
            length = 15.0f;
        }

        float usedLength = length;
        CGPoint start = base;
        CGPoint startSecond = second;
        if (transitioning)
        {
            float offset = (1.0f - progress) * length;
            start = CGPointMake(base.x + offset, base.y + offset);
            startSecond = CGPointMake(second.x + offset, second.y + offset);
        }
        else
        {
            usedLength = progress * length;
        }

        CGPoint startPoint = CGPointMake(pixel + startSecond.x, start.x + 1.0f);
        CGPoint endPoint = CGPointMake(pixel + second.x + usedLength, base.x + usedLength + 1.0f);

        CGContextSetBlendMode(context, kCGBlendModeClear);
        CGContextSetLineWidth(context, 2.0f);
        CGContextMoveToPoint(context, startPoint.x, startPoint.y);
        CGContextAddLineToPoint(context, endPoint.x, endPoint.y);
        CGContextStrokePath(context);
        CGContextSetBlendMode(context, kCGBlendModeNormal);
        CGContextSetStrokeColorWithColor(context, color.CGColor);
        CGContextSetLineWidth(context, xWidth);
        CGContextSetLineCap(context, kCGLineCapRound);
        CGContextSetLineJoin(context, kCGLineJoinRound);
        CGContextMoveToPoint(context, startPoint.x, startPoint.y);
        CGContextAddLineToPoint(context, endPoint.x, endPoint.y);
        CGContextStrokePath(context);
    }
}

@end
