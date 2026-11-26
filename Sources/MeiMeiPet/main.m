#import <AppKit/AppKit.h>
#import <ServiceManagement/ServiceManagement.h>
#import <math.h>

static const CGFloat MMCellWidth = 192.0;
static const CGFloat MMCellHeight = 208.0;

typedef NS_ENUM(NSInteger, MMPetState) {
    MMPetStateIdle,
    MMPetStateWalkRight,
    MMPetStateWalkLeft,
    MMPetStateWave,
    MMPetStateJump,
    MMPetStateFailed,
    MMPetStateWaiting,
    MMPetStatePlaying,
    MMPetStateReview,
};

static NSInteger MMRowForState(MMPetState state) {
    switch (state) {
        case MMPetStateIdle: return 0;
        case MMPetStateWalkRight: return 1;
        case MMPetStateWalkLeft: return 2;
        case MMPetStateWave: return 3;
        case MMPetStateJump: return 4;
        case MMPetStateFailed: return 5;
        case MMPetStateWaiting: return 6;
        case MMPetStatePlaying: return 7;
        case MMPetStateReview: return 8;
    }
}

static NSInteger MMFrameCountForState(MMPetState state) {
    switch (state) {
        case MMPetStateIdle:
        case MMPetStateWaiting:
        case MMPetStatePlaying:
        case MMPetStateReview: return 6;
        case MMPetStateWalkRight:
        case MMPetStateWalkLeft:
        case MMPetStateFailed: return 8;
        case MMPetStateWave: return 4;
        case MMPetStateJump: return 5;
    }
}

static NSTimeInterval MMFrameDurationForState(MMPetState state) {
    switch (state) {
        case MMPetStateWalkRight:
        case MMPetStateWalkLeft:
        case MMPetStatePlaying: return 0.12;
        case MMPetStateWave:
        case MMPetStateJump:
        case MMPetStateFailed: return 0.14;
        case MMPetStateWaiting:
        case MMPetStateReview: return 0.15;
        case MMPetStateIdle: return 0.18;
    }
}

@interface MMSpriteView : NSView
@property(nonatomic, strong) NSImage *spriteSheet;
@property(nonatomic) NSInteger spriteRow;
@property(nonatomic) NSInteger spriteFrame;
@property(nonatomic, copy) void (^doubleClickAction)(void);
@property(nonatomic, copy) NSMenu *(^contextMenuProvider)(void);
- (instancetype)initWithSpriteSheet:(NSImage *)spriteSheet;
- (void)showRow:(NSInteger)row frame:(NSInteger)frame;
@end

@implementation MMSpriteView {
    NSPoint _dragStartMouse;
    NSPoint _dragStartWindow;
}

- (instancetype)initWithSpriteSheet:(NSImage *)spriteSheet {
    self = [super initWithFrame:NSMakeRect(0, 0, MMCellWidth, MMCellHeight)];
    if (self) {
        _spriteSheet = spriteSheet;
        _spriteRow = 0;
        _spriteFrame = 0;
        self.wantsLayer = YES;
        self.layer.backgroundColor = NSColor.clearColor.CGColor;
    }
    return self;
}

- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }

- (void)showRow:(NSInteger)row frame:(NSInteger)frame {
    if (_spriteRow == row && _spriteFrame == frame) return;
    _spriteRow = row;
    _spriteFrame = frame;
    self.needsDisplay = YES;
}

- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSGraphicsContext.currentContext.imageInterpolation = NSImageInterpolationHigh;
    CGFloat sourceY = self.spriteSheet.size.height - (self.spriteRow + 1) * MMCellHeight;
    NSRect source = NSMakeRect(self.spriteFrame * MMCellWidth, sourceY, MMCellWidth, MMCellHeight);
    [self.spriteSheet drawInRect:self.bounds
                       fromRect:source
                      operation:NSCompositingOperationSourceOver
                       fraction:1.0
                 respectFlipped:YES
                          hints:@{NSImageHintInterpolation: @(NSImageInterpolationHigh)}];
}

- (void)mouseDown:(NSEvent *)event {
    if (event.clickCount >= 2) {
        if (self.doubleClickAction) self.doubleClickAction();
        return;
    }
    _dragStartMouse = NSEvent.mouseLocation;
    _dragStartWindow = self.window.frame.origin;
}

- (void)mouseDragged:(NSEvent *)event {
    NSPoint mouse = NSEvent.mouseLocation;
    NSPoint delta = NSMakePoint(mouse.x - _dragStartMouse.x, mouse.y - _dragStartMouse.y);
    [self.window setFrameOrigin:NSMakePoint(_dragStartWindow.x + delta.x, _dragStartWindow.y + delta.y)];
}

- (void)rightMouseDown:(NSEvent *)event {
    if (!self.contextMenuProvider) return;
    NSMenu *menu = self.contextMenuProvider();
    [NSMenu popUpContextMenu:menu withEvent:event forView:self];
}

@end

@interface MMPetController : NSObject
@property(nonatomic, readonly) BOOL visible;
@property(nonatomic) BOOL followsCursor;
@property(nonatomic) BOOL allowsWalking;
@property(nonatomic, readonly) BOOL clickThrough;
@property(nonatomic, copy) void (^visibilityChanged)(BOOL visible);
- (instancetype)initWithSpriteSheet:(NSImage *)spriteSheet;
- (void)show;
- (void)hide;
- (void)stop;
- (void)playViolin;
- (void)wave;
- (void)jump;
- (void)toggleClickThrough;
- (void)setPetScale:(CGFloat)scale;
@end

@implementation MMPetController {
    NSPanel *_panel;
    MMSpriteView *_spriteView;
    NSTimer *_timer;
    MMPetState _state;
    NSInteger _frameIndex;
    NSTimeInterval _frameAccumulator;
    NSTimeInterval _stateElapsed;
    NSTimeInterval _stateDuration;
    NSTimeInterval _previousTick;
    BOOL _clickThrough;
    BOOL _allowsWalking;
}

- (instancetype)initWithSpriteSheet:(NSImage *)spriteSheet {
    self = [super init];
    if (self) {
        _followsCursor = YES;
        _allowsWalking = NO;
        _state = MMPetStateIdle;
        _stateDuration = [self randomIdleDuration];
        _previousTick = NSProcessInfo.processInfo.systemUptime;

        _spriteView = [[MMSpriteView alloc] initWithSpriteSheet:spriteSheet];
        _panel = [[NSPanel alloc] initWithContentRect:NSMakeRect(180, 180, MMCellWidth, MMCellHeight)
                                           styleMask:(NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel)
                                             backing:NSBackingStoreBuffered
                                               defer:NO];
        _panel.contentView = _spriteView;
        _panel.opaque = NO;
        _panel.backgroundColor = NSColor.clearColor;
        _panel.hasShadow = NO;
        _panel.level = NSFloatingWindowLevel;
        _panel.hidesOnDeactivate = NO;
        _panel.movableByWindowBackground = NO;
        _panel.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces |
                                    NSWindowCollectionBehaviorFullScreenAuxiliary |
                                    NSWindowCollectionBehaviorStationary;
        _panel.title = @"Mei Mei the Bunny";
        _panel.releasedWhenClosed = NO;

        __weak typeof(self) weakSelf = self;
        _spriteView.doubleClickAction = ^{ [weakSelf playViolin]; };
        _spriteView.contextMenuProvider = ^NSMenu *{ return [weakSelf contextMenu]; };

        NSRect visibleFrame = NSScreen.mainScreen.visibleFrame;
        [_panel setFrameOrigin:NSMakePoint(NSMaxX(visibleFrame) - MMCellWidth - 48, NSMinY(visibleFrame) + 48)];

        _timer = [NSTimer timerWithTimeInterval:(1.0 / 30.0)
                                         target:self
                                       selector:@selector(tick:)
                                       userInfo:nil
                                        repeats:YES];
        [NSRunLoop.mainRunLoop addTimer:_timer forMode:NSRunLoopCommonModes];
    }
    return self;
}

- (BOOL)visible { return _panel.visible; }
- (BOOL)clickThrough { return _clickThrough; }
- (BOOL)allowsWalking { return _allowsWalking; }

- (void)setAllowsWalking:(BOOL)allowsWalking {
    _allowsWalking = allowsWalking;
    if (!allowsWalking && (_state == MMPetStateWalkLeft || _state == MMPetStateWalkRight)) {
        [self transitionTo:MMPetStateIdle duration:[self randomIdleDuration]];
    }
}

- (void)show {
    [_panel orderFrontRegardless];
    if (self.visibilityChanged) self.visibilityChanged(YES);
}

- (void)hide {
    [_panel orderOut:nil];
    if (self.visibilityChanged) self.visibilityChanged(NO);
}

- (void)stop {
    [_timer invalidate];
    _timer = nil;
}

- (void)playViolin { [self transitionTo:MMPetStatePlaying duration:4.0]; }
- (void)wave { [self transitionTo:MMPetStateWave duration:1.25]; }
- (void)jump { [self transitionTo:MMPetStateJump duration:1.15]; }

- (void)toggleClickThrough {
    _clickThrough = !_clickThrough;
    _panel.ignoresMouseEvents = _clickThrough;
}

- (void)setPetScale:(CGFloat)scale {
    NSRect oldFrame = _panel.frame;
    NSSize size = NSMakeSize(MMCellWidth * scale, MMCellHeight * scale);
    NSPoint origin = NSMakePoint(NSMidX(oldFrame) - size.width / 2.0, NSMinY(oldFrame));
    [_panel setFrame:NSMakeRect(origin.x, origin.y, size.width, size.height) display:YES animate:YES];
}

- (void)tick:(NSTimer *)timer {
    NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    NSTimeInterval delta = MIN(now - _previousTick, 0.1);
    _previousTick = now;
    _stateElapsed += delta;
    _frameAccumulator += delta;

    NSTimeInterval frameDuration = MMFrameDurationForState(_state);
    if (_frameAccumulator >= frameDuration) {
        _frameAccumulator = fmod(_frameAccumulator, frameDuration);
        _frameIndex = (_frameIndex + 1) % MMFrameCountForState(_state);
    }

    [self updateMovement:delta];
    [self updateDisplayedFrame];
    if (_stateElapsed >= _stateDuration) [self chooseNextState];
}

- (void)updateDisplayedFrame {
    if (_state == MMPetStateIdle && self.followsCursor) {
        NSInteger direction = [self cursorDirection];
        NSInteger row = direction < 8 ? 9 : 10;
        NSInteger frame = direction < 8 ? direction : direction - 8;
        [_spriteView showRow:row frame:frame];
    } else {
        [_spriteView showRow:MMRowForState(_state) frame:_frameIndex];
    }
}

- (NSInteger)cursorDirection {
    NSPoint mouse = NSEvent.mouseLocation;
    NSPoint center = NSMakePoint(NSMidX(_panel.frame), NSMidY(_panel.frame));
    CGFloat degrees = atan2(mouse.x - center.x, mouse.y - center.y) * 180.0 / M_PI;
    if (degrees < 0) degrees += 360.0;
    return ((NSInteger)((degrees + 11.25) / 22.5)) % 16;
}

- (void)updateMovement:(NSTimeInterval)delta {
    if (_state != MMPetStateWalkRight && _state != MMPetStateWalkLeft) return;
    NSScreen *screen = _panel.screen ?: NSScreen.mainScreen;
    if (!screen) return;

    NSRect visibleFrame = screen.visibleFrame;
    CGFloat direction = _state == MMPetStateWalkRight ? 1.0 : -1.0;
    NSPoint origin = _panel.frame.origin;
    origin.x += direction * 62.0 * delta;

    if (origin.x + NSWidth(_panel.frame) >= NSMaxX(visibleFrame)) {
        origin.x = NSMaxX(visibleFrame) - NSWidth(_panel.frame);
        [self transitionTo:MMPetStateWalkLeft duration:[self remainingWalkingDuration]];
    } else if (origin.x <= NSMinX(visibleFrame)) {
        origin.x = NSMinX(visibleFrame);
        [self transitionTo:MMPetStateWalkRight duration:[self remainingWalkingDuration]];
    }
    [_panel setFrameOrigin:origin];
}

- (void)chooseNextState {
    uint32_t roll = arc4random_uniform(100);
    if (roll < 42) [self transitionTo:MMPetStateIdle duration:[self randomIdleDuration]];
    else if (roll < 64) [self transitionTo:MMPetStatePlaying duration:[self randomBetween:3.0 maximum:5.0]];
    else if (roll < 72) [self transitionTo:MMPetStateWave duration:1.25];
    else if (roll < 80) [self transitionTo:MMPetStateJump duration:1.15];
    else if (roll < 85) [self transitionTo:MMPetStateWaiting duration:2.1];
    else if (roll < 90) [self transitionTo:MMPetStateReview duration:2.0];
    else if (roll < 94) [self transitionTo:MMPetStateFailed duration:1.7];
    else if (!_allowsWalking) [self transitionTo:MMPetStateIdle duration:[self randomIdleDuration]];
    else if (roll < 97) [self transitionTo:MMPetStateWalkLeft duration:[self randomBetween:3.0 maximum:6.0]];
    else [self transitionTo:MMPetStateWalkRight duration:[self randomBetween:3.0 maximum:6.0]];
}

- (void)transitionTo:(MMPetState)newState duration:(NSTimeInterval)duration {
    _state = newState;
    _stateDuration = duration;
    _stateElapsed = 0;
    _frameAccumulator = 0;
    _frameIndex = 0;
    [self updateDisplayedFrame];
}

- (NSTimeInterval)randomIdleDuration { return [self randomBetween:2.0 maximum:4.5]; }
- (NSTimeInterval)remainingWalkingDuration { return MAX(1.5, _stateDuration - _stateElapsed); }
- (NSTimeInterval)randomBetween:(double)minimum maximum:(double)maximum {
    return minimum + ((double)arc4random_uniform(10000) / 10000.0) * (maximum - minimum);
}

- (NSMenu *)contextMenu {
    NSMenu *menu = [[NSMenu alloc] init];
    [menu addItem:[self contextItem:@"Play Violin" action:@selector(contextPlay)]];
    [menu addItem:[self contextItem:@"Wave" action:@selector(contextWave)]];
    [menu addItem:[self contextItem:@"Jump" action:@selector(contextJump)]];
    [menu addItem:NSMenuItem.separatorItem];
    [menu addItem:[self contextItem:@"Hide Mei Mei" action:@selector(contextHide)]];
    return menu;
}

- (NSMenuItem *)contextItem:(NSString *)title action:(SEL)action {
    NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:title action:action keyEquivalent:@""];
    item.target = self;
    return item;
}

- (void)contextPlay { [self playViolin]; }
- (void)contextWave { [self wave]; }
- (void)contextJump { [self jump]; }
- (void)contextHide { [self hide]; }

@end

@interface MMAppDelegate : NSObject <NSApplicationDelegate>
@end

@implementation MMAppDelegate {
    MMPetController *_petController;
    NSStatusItem *_statusItem;
    __weak NSMenuItem *_showHideItem;
    __weak NSMenuItem *_followCursorItem;
    __weak NSMenuItem *_allowWalkingItem;
    __weak NSMenuItem *_clickThroughItem;
    __weak NSMenuItem *_launchAtLoginItem;
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    NSString *imagePath = [NSBundle.mainBundle pathForResource:@"mei-mei-spritesheet" ofType:@"png"];
    NSImage *spriteSheet = imagePath ? [[NSImage alloc] initWithContentsOfFile:imagePath] : nil;
    if (!spriteSheet) {
        [self showFatalError:@"Could not load mei-mei-spritesheet.png."];
        return;
    }

    _petController = [[MMPetController alloc] initWithSpriteSheet:spriteSheet];
    __weak typeof(self) weakSelf = self;
    _petController.visibilityChanged = ^(BOOL visible) {
        (void)visible;
        [weakSelf refreshMenuState];
    };
    [self configureStatusMenu];
    [_petController show];
    [self refreshMenuState];
}

- (void)applicationWillTerminate:(NSNotification *)notification { [_petController stop]; }

- (void)configureStatusMenu {
    _statusItem = [NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
    _statusItem.button.title = @"🐰";
    _statusItem.button.toolTip = @"Mei Mei the Bunny";

    NSMenu *menu = [[NSMenu alloc] init];
    NSMenuItem *showHide = [self menuItem:@"Hide Mei Mei" action:@selector(toggleVisibility)];
    [menu addItem:showHide];
    _showHideItem = showHide;
    [menu addItem:NSMenuItem.separatorItem];
    [menu addItem:[self menuItem:@"Play Violin" action:@selector(playViolin)]];
    [menu addItem:[self menuItem:@"Wave" action:@selector(wave)]];
    [menu addItem:[self menuItem:@"Jump" action:@selector(jump)]];
    [menu addItem:NSMenuItem.separatorItem];

    NSMenuItem *follow = [self menuItem:@"Follow Cursor" action:@selector(toggleFollowCursor)];
    [menu addItem:follow];
    _followCursorItem = follow;

    NSMenuItem *allowWalking = [self menuItem:@"Allow Walking" action:@selector(toggleWalking)];
    [menu addItem:allowWalking];
    _allowWalkingItem = allowWalking;

    NSMenuItem *clickThrough = [self menuItem:@"Click Through" action:@selector(toggleClickThrough)];
    [menu addItem:clickThrough];
    _clickThroughItem = clickThrough;

    NSMenu *sizeMenu = [[NSMenu alloc] initWithTitle:@"Size"];
    [sizeMenu addItem:[self menuItem:@"75%" action:@selector(sizeSmall)]];
    [sizeMenu addItem:[self menuItem:@"100%" action:@selector(sizeMedium)]];
    [sizeMenu addItem:[self menuItem:@"125%" action:@selector(sizeLarge)]];
    [sizeMenu addItem:[self menuItem:@"150%" action:@selector(sizeExtraLarge)]];
    NSMenuItem *sizeRoot = [[NSMenuItem alloc] initWithTitle:@"Size" action:nil keyEquivalent:@""];
    sizeRoot.submenu = sizeMenu;
    [menu addItem:sizeRoot];

    NSMenuItem *login = [self menuItem:@"Launch at Login" action:@selector(toggleLaunchAtLogin)];
    [menu addItem:login];
    _launchAtLoginItem = login;
    [menu addItem:NSMenuItem.separatorItem];
    [menu addItem:[self menuItem:@"Quit Mei Mei" action:@selector(quit)]];
    _statusItem.menu = menu;
}

- (NSMenuItem *)menuItem:(NSString *)title action:(SEL)action {
    NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:title action:action keyEquivalent:@""];
    item.target = self;
    return item;
}

- (void)refreshMenuState {
    _showHideItem.title = _petController.visible ? @"Hide Mei Mei" : @"Show Mei Mei";
    _followCursorItem.state = _petController.followsCursor ? NSControlStateValueOn : NSControlStateValueOff;
    _allowWalkingItem.state = _petController.allowsWalking ? NSControlStateValueOn : NSControlStateValueOff;
    _clickThroughItem.state = _petController.clickThrough ? NSControlStateValueOn : NSControlStateValueOff;
    _launchAtLoginItem.state = SMAppService.mainAppService.status == SMAppServiceStatusEnabled
        ? NSControlStateValueOn : NSControlStateValueOff;
}

- (void)toggleVisibility {
    _petController.visible ? [_petController hide] : [_petController show];
    [self refreshMenuState];
}

- (void)playViolin { [_petController playViolin]; }
- (void)wave { [_petController wave]; }
- (void)jump { [_petController jump]; }
- (void)toggleFollowCursor {
    _petController.followsCursor = !_petController.followsCursor;
    [self refreshMenuState];
}
- (void)toggleWalking {
    _petController.allowsWalking = !_petController.allowsWalking;
    [self refreshMenuState];
}
- (void)toggleClickThrough {
    [_petController toggleClickThrough];
    [self refreshMenuState];
}
- (void)sizeSmall { [_petController setPetScale:0.75]; }
- (void)sizeMedium { [_petController setPetScale:1.0]; }
- (void)sizeLarge { [_petController setPetScale:1.25]; }
- (void)sizeExtraLarge { [_petController setPetScale:1.5]; }

- (void)toggleLaunchAtLogin {
    NSError *error = nil;
    SMAppService *service = SMAppService.mainAppService;
    BOOL success = service.status == SMAppServiceStatusEnabled
        ? [service unregisterAndReturnError:&error]
        : [service registerAndReturnError:&error];
    if (!success) {
        NSAlert *alert = [[NSAlert alloc] init];
        alert.messageText = @"Could Not Change the Login Setting";
        alert.informativeText = [NSString stringWithFormat:@"Move MeiMeiPet.app to the Applications folder, then try again.\n\n%@",
                                 error.localizedDescription ?: @"Unknown error"];
        [alert runModal];
    }
    [self refreshMenuState];
}

- (void)quit { [NSApplication.sharedApplication terminate:nil]; }

- (void)showFatalError:(NSString *)message {
    NSAlert *alert = [[NSAlert alloc] init];
    alert.alertStyle = NSAlertStyleCritical;
    alert.messageText = @"Mei Mei Could Not Start";
    alert.informativeText = message;
    [alert runModal];
    [NSApplication.sharedApplication terminate:nil];
}

@end

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        (void)argc;
        (void)argv;
        NSApplication *application = NSApplication.sharedApplication;
        MMAppDelegate *delegate = [[MMAppDelegate alloc] init];
        application.delegate = delegate;
        [application setActivationPolicy:NSApplicationActivationPolicyAccessory];
        [application run];
        (void)delegate;
    }
    return 0;
}
