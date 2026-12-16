#import <Foundation/Foundation.h>
#import "../OnegramRuntime/OGCrashSession.h"

@interface TGCrashReportCenter : NSObject

+ (bool)reportsEnabled;
+ (void)setReportsEnabled:(bool)enabled;
+ (NSString *)pendingReportPath;
+ (void)startMonitoring;

+ (void)archiveDidFinish;
+ (void)mainInterfaceDidAppear;
+ (bool)previousSessionEndedExternally:(const OGCrashSessionRecord *)record;
+ (void)prepareForExpectedTermination;

@end
