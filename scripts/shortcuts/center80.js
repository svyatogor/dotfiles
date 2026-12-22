// Resize the frontmost window relative to its current display and center it:
//   - External display: 80% width x 80% height
//   - Built-in display: 80% width x 100% height
// Uses read-only AppKit/CoreGraphics APIs (no Accessibility permission needed).
function run() {
  ObjC.import("AppKit");
  ObjC.import("CoreGraphics");

  var frontApp = $.NSWorkspace.sharedWorkspace.frontmostApplication;
  var frontPid = frontApp ? frontApp.processIdentifier : -1;
  var appName = frontApp ? ObjC.unwrap(frontApp.localizedName) : "";
  var list = $.CGWindowListCopyWindowInfo(
    $.kCGWindowListOptionOnScreenOnly | $.kCGWindowListExcludeDesktopElements,
    $.kCGNullWindowID
  );

  var win = null;
  for (var i = 0, n = $.CFArrayGetCount(list); i < n; i++) {
    var d = ObjC.castRefToObject($.CFArrayGetValueAtIndex(list, i));
    if (ObjC.unwrap(d.objectForKey("kCGWindowLayer")) !== 0) continue;
    if (ObjC.unwrap(d.objectForKey("kCGWindowOwnerPID")) !== frontPid) continue;
    var b = d.objectForKey("kCGWindowBounds");
    var w = ObjC.unwrap(b.objectForKey("Width"));
    var h = ObjC.unwrap(b.objectForKey("Height"));
    if (w > 200 && h > 100) {
      var owner = d.objectForKey("kCGWindowOwnerName");
      if (owner && !owner.isNil()) appName = ObjC.unwrap(owner);
      win = {
        x: ObjC.unwrap(b.objectForKey("X")),
        y: ObjC.unwrap(b.objectForKey("Y")),
        w: w,
        h: h,
      };
      break;
    }
  }

  var screens = $.NSScreen.screens;
  var mainH = screens.objectAtIndex(0).frame.size.height;
  var screen = $.NSScreen.mainScreen;
  if (win) {
    var cx = win.x + win.w / 2;
    var cy = win.y + win.h / 2;
    for (var j = 0; j < screens.count; j++) {
      var s = screens.objectAtIndex(j);
      var f = s.frame;
      var sx = f.origin.x;
      var sy = mainH - (f.origin.y + f.size.height);
      if (cx >= sx && cx <= sx + f.size.width && cy >= sy && cy <= sy + f.size.height) {
        screen = s;
        break;
      }
    }
  }

  var id = ObjC.unwrap(screen.deviceDescription.objectForKey("NSScreenNumber"));
  var builtin = $.CGDisplayIsBuiltin(id) !== 0;
  var vf = screen.visibleFrame;
  var vx = vf.origin.x;
  var vy = mainH - (vf.origin.y + vf.size.height);

  var tw = Math.round(vf.size.width * 0.8);
  var th = Math.round(vf.size.height * (builtin ? 1.0 : 0.8));
  var tx = Math.round(vx + (vf.size.width - tw) / 2);
  var ty = Math.round(vy + (vf.size.height - th) / 2);

  return JSON.stringify({ app: appName, x: tx, y: ty, w: tw, h: th });
}
