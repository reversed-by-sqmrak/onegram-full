#import "VLLatencyState.h"
#import "VLESSConfig.h"
#include <string.h>

@implementation VLLatencyState

- (void)dealloc {
    [config release];
    [failure release];
    [super dealloc];
}

- (void)forgetMeasurements {
    pingedAt = 0.0;
    pingMs = -1;
    memset(&pingSamples, 0, sizeof(pingSamples));
    pingFailures = 0;
    checkedAt = 0.0;
    checkMs = -1;
    memset(&checkSamples, 0, sizeof(checkSamples));
    checkFailures = 0;
    checked = NO;
    [failure release];
    failure = nil;
}

- (BOOL)unavailable {
    if (checkFailures > 2) return YES;
    if (!datagram && pingFailures > 2) return YES;
    return NO;
}

- (int)dueJobAt:(double)now allowCheck:(BOOL)allowCheck {
    if (!datagram && pingedAt <= 0.0) return 0;
    if (allowCheck) {
        double checkInterval;
        if (checkFailures != 0) {
            checkInterval = checkFailures < 3 ? 1.0 : 5.0;
        } else {
            checkInterval = [config protocol] == 7 ? 3.0 : 15.0;
        }
        if (!checked || now - checkedAt >= checkInterval) return 1;
    }
    double pingInterval;
    if (pingFailures == 0) {
        pingInterval = 3.0;
    } else if (pingFailures < 3) {
        pingInterval = 1.0;
    } else {
        pingInterval = datagram ? 30.0 : 5.0;
    }
    if (now - pingedAt < pingInterval) return -1;
    return 0;
}

@end
