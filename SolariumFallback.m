#import <Cocoa/Cocoa.h>
#import <dlfcn.h>
#import <objc/runtime.h>

typedef bool (*FeatureEnabledFn)(const char *, const char *);

static const void *kFallbackViewKey = &kFallbackViewKey;

static BOOL solariumDisabled(void) {
  FeatureEnabledFn featureEnabled = (FeatureEnabledFn)dlsym(RTLD_DEFAULT, "_os_feature_enabled_simple_impl");
  return featureEnabled && !featureEnabled("SwiftUI", "Solarium");
}

static void installFallbackIfNeeded(NSView *view) {
  if (!solariumDisabled()) {
    return;
  }

  if (objc_getAssociatedObject(view, kFallbackViewKey)) {
    return;
  }

  NSVisualEffectView *fallback = [[NSVisualEffectView alloc] initWithFrame:view.bounds];
  fallback.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
  fallback.material = NSVisualEffectMaterialPopover;
  fallback.blendingMode = NSVisualEffectBlendingModeBehindWindow;
  fallback.state = NSVisualEffectStateActive;

  [view addSubview:fallback positioned:NSWindowBelow relativeTo:nil];
  objc_setAssociatedObject(view, kFallbackViewKey, fallback, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void swizzleInstanceMethod(Class cls, SEL original, SEL replacement) {
  Method originalMethod = class_getInstanceMethod(cls, original);
  Method replacementMethod = class_getInstanceMethod(cls, replacement);
  if (!originalMethod || !replacementMethod) {
    return;
  }
  method_exchangeImplementations(originalMethod, replacementMethod);
}

@interface NSView (SolariumFallback)
- (void)sf_didMoveToWindow;
- (void)sf_viewDidMoveToWindow;
- (void)sf_layout;
@end

@implementation NSView (SolariumFallback)

- (void)sf_didMoveToWindow {
  [self sf_didMoveToWindow];
  if ([self isKindOfClass:NSClassFromString(@"NSGlassEffectView")]) {
    installFallbackIfNeeded(self);
  }
}

- (void)sf_viewDidMoveToWindow {
  [self sf_viewDidMoveToWindow];
  if ([self isKindOfClass:NSClassFromString(@"NSGlassEffectView")]) {
    installFallbackIfNeeded(self);
  }
}

- (void)sf_layout {
  [self sf_layout];
  if ([self isKindOfClass:NSClassFromString(@"NSGlassEffectView")]) {
    installFallbackIfNeeded(self);
    NSView *fallback = objc_getAssociatedObject(self, kFallbackViewKey);
    fallback.frame = self.bounds;
  }
}

@end

__attribute__((constructor))
static void loadSolariumFallback(void) {
  Class cls = NSClassFromString(@"NSView");
  swizzleInstanceMethod(cls, @selector(didMoveToWindow), @selector(sf_didMoveToWindow));
  swizzleInstanceMethod(cls, @selector(viewDidMoveToWindow), @selector(sf_viewDidMoveToWindow));
  swizzleInstanceMethod(cls, @selector(layout), @selector(sf_layout));
}
