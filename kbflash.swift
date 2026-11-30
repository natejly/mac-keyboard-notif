import Foundation

guard Bundle(path: "/System/Library/PrivateFrameworks/CoreBrightness.framework")?.load() == true,
      let cls = NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type else {
    fputs("kbflash: cannot load KeyboardBrightnessClient\n", stderr); exit(1)
}
let kb = cls.init()

func imp<T>(_ sel: String, _ t: T.Type) -> T? {
    let s = NSSelectorFromString(sel)
    guard kb.responds(to: s), let m = kb.method(for: s) else {
        fputs("kbflash: missing selector \(sel)\n", stderr); return nil
    }
    return unsafeBitCast(m, to: t)
}
typealias GetF = @convention(c) (AnyObject, Selector, UInt64) -> Float
typealias SetF = @convention(c) (AnyObject, Selector, Float, UInt64) -> Bool
typealias SetFadeF = @convention(c) (AnyObject, Selector, Float, Int32, Bool, UInt64) -> Bool
typealias AutoGetF = @convention(c) (AnyObject, Selector, UInt64) -> Bool
typealias AutoSetF = @convention(c) (AnyObject, Selector, Bool, UInt64) -> Bool

let getB = imp("brightnessForKeyboard:", GetF.self)
let setB = imp("setBrightness:forKeyboard:", SetF.self)
let setFade = imp("setBrightness:fadeSpeed:commit:forKeyboard:", SetFadeF.self)
let autoGet = imp("isAutoBrightnessEnabledForKeyboard:", AutoGetF.self)
let autoSet = imp("enableAutoBrightness:forKeyboard:", AutoSetF.self)
guard let getB else { exit(1) }

var kid: UInt64 = 1
if let ids = kb.perform(NSSelectorFromString("copyKeyboardBacklightIDs"))?.takeRetainedValue() as? [NSNumber],
   let f = ids.first { kid = f.uint64Value }
let get = { getB(kb, NSSelectorFromString("brightnessForKeyboard:"), kid) }

if CommandLine.arguments.dropFirst().first == "--get" { print(get()); exit(0) }

func set(_ v: Float) {
    if let setFade { _ = setFade(kb, NSSelectorFromString("setBrightness:fadeSpeed:commit:forKeyboard:"), v, 0, true, kid) }
    else if let setB { _ = setB(kb, NSSelectorFromString("setBrightness:forKeyboard:"), v, kid) }
}

let fd = open("/tmp/kbflash.lock", O_CREAT | O_RDWR, 0o644)
if flock(fd, LOCK_EX | LOCK_NB) != 0 { exit(0) }

let args = CommandLine.arguments
let count = args.count > 1 ? Int(args[1]) ?? 3 : 3
let ms = args.count > 2 ? UInt32(args[2]) ?? 150 : 150

let orig = get()
let wasAuto = autoGet?(kb, NSSelectorFromString("isAutoBrightnessEnabledForKeyboard:"), kid) ?? false
func restore() {
    set(orig)
    if wasAuto { _ = autoSet?(kb, NSSelectorFromString("enableAutoBrightness:forKeyboard:"), true, kid) }
}
for s in [SIGINT, SIGTERM] {
    signal(s, SIG_IGN)
    let src = DispatchSource.makeSignalSource(signal: s, queue: .main)
    src.setEventHandler { restore(); exit(0) }
    src.resume()
    _ = Unmanaged.passRetained(src)
}
DispatchQueue.global().async {
    if wasAuto { _ = autoSet?(kb, NSSelectorFromString("enableAutoBrightness:forKeyboard:"), false, kid) }
    for _ in 0..<count {
        set(1.0); usleep(ms * 1000)
        set(0.0); usleep(ms * 1000)
    }
    restore(); exit(0)
}
dispatchMain()
