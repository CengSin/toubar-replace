#import "TouchBarPrivateAPI.h"
#import <AppKit/AppKit.h>

#include <dlfcn.h>
#include <objc/message.h>

@interface NSTouchBar (TBRSystemModal)
+ (void)presentSystemModalTouchBar:(NSTouchBar *)touchBar
                         placement:(int64_t)placement
          systemTrayItemIdentifier:(NSTouchBarItemIdentifier _Nullable)identifier;
+ (void)dismissSystemModalTouchBar:(NSTouchBar *)touchBar;
@end

typedef CGDisplayStreamRef _Nullable (*TBRCreateStreamFunction)(
    uint32_t displayID,
    dispatch_queue_t queue,
    CGDisplayStreamFrameAvailableHandler handler
);
typedef CGError (*TBRStreamControlFunction)(CGDisplayStreamRef stream);
typedef int32_t (*TBRGetStatusFunction)(void);
typedef void (*TBRSetStatusFunction)(int32_t status);
typedef void (*TBRSetSystemModalCloseBoxFunction)(bool showsCloseBox);
typedef int32_t (*TBRMainConnectionFunction)(void);
typedef CFArrayRef (*TBRCopyManagedDisplaySpacesFunction)(int32_t connection);

static void *TBRLoadFramework(const char *path) {
    return dlopen(path, RTLD_LAZY | RTLD_LOCAL);
}

bool TBRGetCurrentSpaceForDisplay(uint32_t displayID, uint64_t *spaceID, int32_t *spaceType) {
    static TBRMainConnectionFunction mainConnection;
    static TBRCopyManagedDisplaySpacesFunction copySpaces;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        void *handle = TBRLoadFramework(
            "/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight"
        );
        if (handle != NULL) {
            mainConnection = (TBRMainConnectionFunction)dlsym(handle, "SLSMainConnectionID");
            copySpaces = (TBRCopyManagedDisplaySpacesFunction)dlsym(handle, "SLSCopyManagedDisplaySpaces");
        }
    });
    if (mainConnection == NULL || copySpaces == NULL) { return false; }
    CFUUIDRef uuid = CGDisplayCreateUUIDFromDisplayID(displayID);
    if (uuid == NULL) { return false; }
    NSString *identifier = CFBridgingRelease(CFUUIDCreateString(NULL, uuid));
    CFRelease(uuid);
    NSArray *displays = CFBridgingRelease(copySpaces(mainConnection()));
    for (id entry in displays) {
        if (![entry isKindOfClass:NSDictionary.class]) { continue; }
        NSString *displayIdentifier = entry[@"Display Identifier"];
        bool matches = [identifier isEqual:displayIdentifier]
            || (![NSScreen screensHaveSeparateSpaces] && [@"Main" isEqual:displayIdentifier]);
        if (!matches) { continue; }
        id current = entry[@"Current Space"];
        if (![current isKindOfClass:NSDictionary.class]) { return false; }
        NSNumber *currentID = current[@"ManagedSpaceID"] ?: current[@"id64"];
        NSNumber *currentType = current[@"type"];
        if (![currentID isKindOfClass:NSNumber.class]
            || ![currentType isKindOfClass:NSNumber.class]
            || currentID.unsignedLongLongValue == 0) { return false; }
        *spaceID = currentID.unsignedLongLongValue;
        *spaceType = currentType.intValue;
        return true;
    }
    return false;
}

static TBRCreateStreamFunction TBRResolveCreateTouchBarDisplayStream(void) {
    static TBRCreateStreamFunction createStream;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        void *handle = TBRLoadFramework(
            "/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight"
        );
        if (handle != NULL) {
            createStream = (TBRCreateStreamFunction)dlsym(
                handle,
                "SLSDFRDisplayStreamCreate"
            );
        }
    });
    return createStream;
}

bool TBRCanCreateTouchBarDisplayStream(void) {
    return TBRResolveCreateTouchBarDisplayStream() != NULL;
}

bool TBRCanInstantiateTouchBarDisplayStream(void) {
    static bool canInstantiate;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        if (!TBRCanCreateTouchBarDisplayStream()) {
            canInstantiate = false;
            return;
        }
        dispatch_queue_t queue = dispatch_queue_create(
            "com.toubarreplace.dfr-probe",
            DISPATCH_QUEUE_SERIAL
        );
        CGDisplayStreamRef stream = TBRCreateTouchBarDisplayStream(
            queue,
            ^(CGDisplayStreamFrameStatus status,
              uint64_t displayTime,
              IOSurfaceRef _Nullable frameSurface,
              CGDisplayStreamUpdateRef _Nullable updateRef) {
                (void)status;
                (void)displayTime;
                (void)frameSurface;
                (void)updateRef;
            }
        );
        if (stream == NULL) {
            canInstantiate = false;
            return;
        }
        CFRelease(stream);
        canInstantiate = true;
    });
    return canInstantiate;
}

CGDisplayStreamRef _Nullable TBRCreateTouchBarDisplayStream(
    dispatch_queue_t queue,
    CGDisplayStreamFrameAvailableHandler handler
) {
    TBRCreateStreamFunction createStream = TBRResolveCreateTouchBarDisplayStream();
    return createStream == NULL ? NULL : createStream(0, queue, handler);
}

static TBRStreamControlFunction TBRResolveStreamFunction(const char *name) {
    void *handle = TBRLoadFramework(
        "/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics"
    );
    return handle == NULL
        ? NULL
        : (TBRStreamControlFunction)dlsym(handle, name);
}

CGError TBRStartDisplayStream(CGDisplayStreamRef stream) {
    static TBRStreamControlFunction startStream;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        startStream = TBRResolveStreamFunction("CGDisplayStreamStart");
    });
    return startStream == NULL ? 1000 : startStream(stream);
}

CGError TBRStopDisplayStream(CGDisplayStreamRef stream) {
    static TBRStreamControlFunction stopStream;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        stopStream = TBRResolveStreamFunction("CGDisplayStreamStop");
    });
    return stopStream == NULL ? 1000 : stopStream(stream);
}

int32_t TBRGetTouchBarStatus(void) {
    static TBRGetStatusFunction getStatus;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        void *handle = TBRLoadFramework(
            "/System/Library/PrivateFrameworks/"
            "DFRFoundation.framework/DFRFoundation"
        );
        if (handle != NULL) {
            getStatus = (TBRGetStatusFunction)dlsym(handle, "DFRGetStatus");
        }
    });
    return getStatus == NULL ? -1 : getStatus();
}

void TBRSetTouchBarStatus(int32_t status) {
    static TBRSetStatusFunction setStatus;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        void *handle = TBRLoadFramework(
            "/System/Library/PrivateFrameworks/"
            "DFRFoundation.framework/DFRFoundation"
        );
        if (handle != NULL) {
            setStatus = (TBRSetStatusFunction)dlsym(handle, "DFRSetStatus");
        }
    });
    if (setStatus != NULL) {
        setStatus(status);
    }
}

bool TBRSetPresentationMode(NSString *mode) {
    static NSString *(*modeKey)(NSInteger);
    static NSInteger (*modeFromKey)(NSString *, void *);
    static void (*setDefault)(NSInteger);
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        void *handle = TBRLoadFramework(
            "/System/Library/PrivateFrameworks/DFRFoundation.framework/DFRFoundation"
        );
        if (handle != NULL) {
            modeKey = dlsym(handle, "_DFRPresentationModeKey");
            modeFromKey = dlsym(handle, "_DFRPresentationModeFromKey");
            setDefault = dlsym(handle, "DFRPresentationModeSetDefault");
        }
    });
    if (!modeKey || !modeFromKey || !setDefault) { return false; }
    NSInteger value = modeFromKey(mode, NULL);
    if (value < 0 || value >= 8 || ![modeKey(value) isEqualToString:mode]) { return false; }
    setDefault(value);
    return true;
}

bool TBRCanPresentSystemModalTouchBar(void) {
    return [NSTouchBar respondsToSelector:
        @selector(presentSystemModalTouchBar:placement:systemTrayItemIdentifier:)]
        && [NSTouchBar respondsToSelector:
            @selector(dismissSystemModalTouchBar:)];
}

void TBRSetSystemModalShowsCloseBoxWhenFrontMost(bool showsCloseBox) {
    static TBRSetSystemModalCloseBoxFunction setShowsCloseBox;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        void *handle = TBRLoadFramework(
            "/System/Library/PrivateFrameworks/"
            "DFRFoundation.framework/DFRFoundation"
        );
        if (handle != NULL) {
            setShowsCloseBox = (TBRSetSystemModalCloseBoxFunction)dlsym(
                handle,
                "DFRSystemModalShowsCloseBoxWhenFrontMost"
            );
        }
    });
    if (setShowsCloseBox != NULL) {
        setShowsCloseBox(showsCloseBox);
    }
}

static uint64_t TBRModalPresentationGeneration = 0;

static void TBRHideSystemModalCloseButtonNow(void) {
    if (CGEventSourceFlagsState(kCGEventSourceStateHIDSystemState)
        & kCGEventFlagMaskSecondaryFn) { return; }
    Class functionRowClass = NSClassFromString(@"NSFunctionRow");
    SEL topLevelViewsSelector = NSSelectorFromString(
        @"_topLevelFunctionRowViews"
    );
    if (functionRowClass == Nil
        || ![functionRowClass respondsToSelector:topLevelViewsSelector]) {
        return;
    }

    typedef NSArray<NSView *> *(*TBRTopLevelViewsFunction)(id, SEL);
    NSArray<NSView *> *views = ((TBRTopLevelViewsFunction)objc_msgSend)(
        functionRowClass,
        topLevelViewsSelector
    );
    for (NSView *view in views) {
        if (![NSStringFromClass(view.class)
            isEqualToString:@"NSFunctionRowBackgroundColorView"]) {
            continue;
        }
        for (NSView *subview in view.subviews) {
            if (![subview isKindOfClass:NSStackView.class]) {
                continue;
            }
            for (NSView *stackSubview in subview.subviews) {
                if ([stackSubview isKindOfClass:NSButton.class]) {
                    stackSubview.hidden = YES;
                    return;
                }
            }
        }
    }
}

void TBRHideSystemModalCloseButton(void) {
    uint64_t generation = TBRModalPresentationGeneration;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (generation != TBRModalPresentationGeneration) { return; }
        TBRHideSystemModalCloseButtonNow();
    });
    dispatch_after(
        dispatch_time(DISPATCH_TIME_NOW, 100 * NSEC_PER_MSEC),
        dispatch_get_main_queue(),
        ^{
            if (generation != TBRModalPresentationGeneration) { return; }
            TBRHideSystemModalCloseButtonNow();
        }
    );
}

void TBRPresentSystemModalTouchBar(NSTouchBar *touchBar, int64_t placement) {
    TBRModalPresentationGeneration += 1;
    if (!TBRCanPresentSystemModalTouchBar()) {
        return;
    }
    [NSTouchBar presentSystemModalTouchBar:touchBar
                                placement:placement
                 systemTrayItemIdentifier:nil];
}

void TBRDismissSystemModalTouchBar(NSTouchBar *touchBar) {
    TBRModalPresentationGeneration += 1;
    if (![NSTouchBar respondsToSelector:
        @selector(dismissSystemModalTouchBar:)]) {
        return;
    }
    [NSTouchBar dismissSystemModalTouchBar:touchBar];
}
