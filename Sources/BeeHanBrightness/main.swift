#if canImport(AppKit)
    import AppKit

    let app = NSApplication.shared
    app.delegate = appDelegate
    item.button?.image = menuBarIcon()
    setUpMenu()

    defaults.register(defaults: ["updateEvery": isBeta(appVersion) ? 86400 : 604800])
    let updates = Timer(timeInterval: 600, target: app, selector: #selector(NSApplication.autoCheck), userInfo: nil, repeats: true)
    updates.tolerance = 60
    RunLoop.main.add(updates, forMode: .common)
    rememberBeta(appVersion, in: defaults)
    app.autoCheck()

    NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: nil) { _ in
        if depth > 0, let d = builtin() { gamma(d, 1) }
    }

    // ponytail: one 1 s poll covers trust and gamma resets; move to notifications if it ever costs anything.
    let poll = Timer(timeInterval: 1, repeats: true) { _ in
        // An untrusted tap is still created, with its events silently dropped, so gate on trust.
        if tap == nil, AXIsProcessTrusted() { startTap() }
        guard depth > 0, let d = builtin() else { return }
        // Raised elsewhere: leave sub-zero. Uses step(): just after a held F1 crosses in, macOS's fade still reads above dot.
        let f = dims[min(depth, dims.count) - 1]  // off keeps the darkest gamma
        if let b = backlight(d), step(b) > dot { depth = 0; gamma(d, 1) } else if abs(gammaTop(d) - f) > 0.01 { gamma(d, f) }  // macOS resets gamma on wake and display changes
    }
    RunLoop.main.add(poll, forMode: .common)  // while an update question is open too

    _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    DispatchQueue.main.async { app.showUpdateComplete() }  // once the app is running
    // No menu bar of its own shows, but its keys still work: Cmd-W and Cmd-Q close the window in front. Quitting would
    // take the brightness keys and sub-zero away.
    let keys = NSMenu()
    for key in ["w", "q"] { keys.addItem(withTitle: "", action: #selector(NSWindow.performClose(_:)), keyEquivalent: key) }
    app.mainMenu = NSMenu()
    app.mainMenu?.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = keys
    app.run()
#endif
