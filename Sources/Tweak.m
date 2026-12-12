// SPDX-License-Identifier: MIT
// Copyright (c) 2026 OwnGoal Studio
//
// NiceLogXFix: a compatibility shim for NiceLogX on iOS 17.
//
// NiceLogX walks the elements of a UIEditMenu when the system replaces a
// visible edit menu (paste / split / translate / AutoFill) and asks each
// element for -identifier. UIMenuElement itself declares no -identifier, so
// an element that is not a UICommand or UIAction raises
// NSInvalidArgumentException in -[_UIEditMenuContentPresentation
// _displayMenu:reason:] and takes the host process down with it.
//
// The fix adds -identifier to UIMenuElement at run time: class_addMethod
// only ever adds, so a subclass's own implementation (UICommand, UIAction)
// keeps winning, and nothing of NiceLogX is touched.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <os/log.h>
#import <substrate.h>

static os_log_t TweakLog(void) {
    static os_log_t log;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        log = os_log_create(LUROS_PACKAGE_ID, "tweak");
    });
    return log;
}

// -identifier for any UIMenuElement subclass that lacks one. Callers expect
// an NSString (a UIMenuIdentifier), so the title is used and "" is the floor.
static id UIMenuElementIdentifier(id self, SEL _cmd) {
    (void)_cmd;
    id title = nil;
    if ([self respondsToSelector:@selector(title)]) {
        title = [(UIMenuElement *)self title];
    }
    if ([title isKindOfClass:[NSString class]]) {
        return title;
    }
    return @"";
}

static BOOL InstallIdentifierFallback(void) {
    Class element = objc_getClass("UIMenuElement");
    if (element == Nil) {
        os_log(TweakLog(), "NiceLogXFix: UIMenuElement not found, nothing patched");
        return NO;
    }
    BOOL added = class_addMethod(element, @selector(identifier),
                                (IMP)UIMenuElementIdentifier, "@@:");
    if (added) {
        os_log(TweakLog(), "NiceLogXFix: -[UIMenuElement identifier] added");
    } else {
        os_log(TweakLog(), "NiceLogXFix: -[UIMenuElement identifier] already present, left alone");
    }
    return added;
}

__attribute__((constructor)) static void TweakInitialize(void) {
    // Luros's confirm_loaded looks for this exact marker and build id under
    // the package id's subsystem. Keep the line, and keep it public.
    os_log(TweakLog(), "LurosLoaded %{public}s in %{public}s", LUROS_BUILD_ID, getprogname());

    InstallIdentifierFallback();
}
