import AVFoundation
import Carbon.HIToolbox
import Cocoa
import CoreServices
import ServiceManagement
import SwiftUI

let teal = NSColor(name: nil) { a in
  a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    ? NSColor(srgbRed: 0.36, green: 0.85, blue: 0.75, alpha: 1)
    : NSColor(srgbRed: 0.035, green: 0.42, blue: 0.39, alpha: 1)
}
func definition(_ term: String) -> String? {
  guard !term.isEmpty, term.utf16.count <= 200 else { return nil }
  for q in [term, term.lowercased()] {
    if let d = DCSCopyTextDefinition(nil, q as CFString, CFRangeMake(0, q.utf16.count))?
      .takeRetainedValue() as String?, !d.isEmpty
    {
      return d.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    if term == term.lowercased() { break }
  }
  return nil
}
final class Window: NSPanel {
  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { true }
}
final class Surface: NSView {
  override var isFlipped: Bool { true }
}
class App: NSObject, NSApplicationDelegate, NSWindowDelegate, NSTextFieldDelegate {
  let desk = Desk()
  var preferences: NSWindow?
  var currencyMode = false
  var star: NSButton!
  var refresh: NSButton!
  var sourceLink: NSButton!
  var lastSuccess: String?
  var activeHot: UInt32 = 0
  var panel: Window!
  let canvas = Surface()
  let field = NSTextField()
  let scroll = NSScrollView()
  let text = NSTextView()
  let hint = NSTextField(labelWithString: "")
  let caption = NSTextField(labelWithString: "")
  let rule = NSBox()
  let conversions = NSScrollView()
  let rows = Surface()
  let actionHint = NSTextField(labelWithString: "")
  var copyReset: DispatchWorkItem?
  var activeQuery: String?
  var firstUnit: UnitButton?
  var book: NSButton!
  var speak: NSButton!
  var clear: NSButton!
  var examples = [NSButton]()
  var status: NSStatusItem!
  var hot: EventHotKeyRef?
  var shortcut = "菜单栏"
  var oldApp: NSRunningApplication?
  var monitor: Any?
  let speaker = AVSpeechSynthesizer()
  let worker = DispatchQueue(label: "wordlookup", qos: .userInitiated)
  var revision = 0
  var pending: DispatchWorkItem?
  var top: CGFloat = 0
  let width: CGFloat = 600
  var term: String { field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines) }
  func applicationDidFinishLaunching(_ notification: Notification) {
    NSApp.setActivationPolicy(.accessory)
    desk.owner = self
    setup()
    NSApp.servicesProvider = self
    installShortcut()
    status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    if let b = status.button {
      b.image =
        NSImage(systemSymbolName: "character.book.closed", accessibilityDescription: "随手查词")
        ?? NSImage(systemSymbolName: "book", accessibilityDescription: "随手查词")
      b.toolTip = "随手查词  \(shortcut)   ·   右键查看设置"
      b.target = self
      b.action = #selector(clicked(_:))
      b.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }
    monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
      guard let s = self else { return e }
      if s.preferences?.isKeyWindow == true
        && e.modifierFlags.intersection([.command, .option, .control, .shift]) == .command
      {
        switch Int(e.keyCode) {
        case kVK_ANSI_W: s.preferences?.performClose(nil)
        case kVK_ANSI_Q: NSApp.terminate(nil)
        case kVK_ANSI_C: NSApp.sendAction(#selector(NSText.copy(_:)), to: nil, from: nil)
        case kVK_ANSI_X: NSApp.sendAction(#selector(NSText.cut(_:)), to: nil, from: nil)
        case kVK_ANSI_V: NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: nil)
        case kVK_ANSI_A: NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: nil)
        default: return e
        }
        return nil
      }
      guard s.panel.isKeyWindow else { return e }
      let flags = e.modifierFlags.intersection([.control, .option, .shift, .command])
      if flags == .command {
        switch Int(e.keyCode) {
        case kVK_ANSI_L: s.focus()
        case kVK_ANSI_D: s.toggleFavorite()
        case kVK_ANSI_Comma: s.general()
        case kVK_Return:
          if let first = s.firstUnit, s.activeQuery == s.term {
            s.copyResult(first)
          } else if s.activeQuery == nil {
            s.openBook()
          }
        case kVK_ANSI_W: s.hide()
        case kVK_ANSI_Q: NSApp.terminate(nil)
        case kVK_ANSI_C: NSApp.sendAction(#selector(NSText.copy(_:)), to: nil, from: nil)
        case kVK_ANSI_X: NSApp.sendAction(#selector(NSText.cut(_:)), to: nil, from: nil)
        case kVK_ANSI_V: NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: nil)
        case kVK_ANSI_A: NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: nil)
        default: return e
        }
        return nil
      }
      if e.keyCode == kVK_Escape, (s.field.currentEditor() as? NSTextView)?.hasMarkedText() != true
      {
        s.hide()
        return nil
      }
      return e
    }
    render(nil)
    if !CommandLine.arguments.contains("--silent")
      && NSAppleEventManager.shared().currentAppleEvent?.paramDescriptor(forKeyword: keyAEPropData)?
        .enumCodeValue != keyAELaunchedAsLogInItem
    {
      show()
    }
  }
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    show()
    return true
  }
  func installShortcut() {
    var spec = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    let ok = InstallEventHandler(
      GetApplicationEventTarget(),
      { _, _, ptr in
        if let p = ptr { Unmanaged<App>.fromOpaque(p).takeUnretainedValue().toggle() }
        return noErr
      }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), nil)
    guard ok == noErr else { return }
    if bind(desk.modifier, desk.letter) { return }
    for mask in [0, 1, 4] where bind(mask, "D") {
      desk.keyNotice = "原快捷键被占用，已临时切换到 " + shortcut
      return
    }
    desk.keyNotice = "快捷键注册失败，请选择其他组合。"
  }
  func bind(_ mask: Int, _ letter: String) -> Bool {
    guard let idx = Desk.keys.firstIndex(of: letter), Desk.flags.indices.contains(mask) else {
      return false
    }
    let label = ["⌥", "⌃ ⌥", "⇧ ⌘", "⌥ ⌘", "⌃ ⇧"][mask] + " " + letter
    if shortcut != label {
      var ref: EventHotKeyRef?
      let result = RegisterEventHotKey(
        Desk.codes[idx], UInt32(Desk.flags[mask]),
        EventHotKeyID(signature: 0x5353_4344, id: activeHot + 1), GetApplicationEventTarget(), 0,
        &ref)
      guard result == noErr, let ref = ref else { return false }
      if let old = hot { UnregisterEventHotKey(old) }
      activeHot += 1
      hot = ref
      shortcut = label
    }
    desk.shortcutName = shortcut
    desk.modifier = mask
    desk.letter = letter
    status?.button?.toolTip = "随手查词  " + shortcut + "   ·   右键查看设置"
    syncFooter()
    return true
  }
  func applyShortcut() {
    if bind(desk.modifier, desk.letter) {
      desk.store.set(desk.letter, forKey: "key")
      desk.store.set(desk.modifier, forKey: "modifier")
      desk.keyNotice = "已保存，按 " + shortcut + " 呼出浮窗。"
    } else {
      desk.keyNotice = "该组合键已被占用，原快捷键保持不变。"
    }
  }
  func showPane(_ tab: Pane) {
    hide(false)
    if preferences == nil {
      let host = NSHostingController(rootView: Preferences(desk: desk))
      let window = NSWindow(contentViewController: host)
      window.styleMask = [.titled, .closable, .miniaturizable]
      window.isReleasedWhenClosed = false
      window.title = "随手查词"
      window.center()
      preferences = window
    }
    desk.tab = tab
    NSApp.activate(ignoringOtherApps: true)
    preferences?.makeKeyAndOrderFront(nil)
  }
  @objc func general() { showPane(.general) }
  @objc func favorites() { showPane(.favorites) }
  @objc func history() { showPane(.history) }
  @objc func policy() { showPane(.privacy) }
  @objc func help() { showPane(.help) }
  @objc func refreshFX() { desk.updateRates() }
  @objc func showSource() { NSWorkspace.shared.open(Rates.source) }
  func updateStar() {
    let saved = desk.favorites.contains(term)
    star.image = NSImage(
      systemSymbolName: saved ? "star.fill" : "star",
      accessibilityDescription: saved ? "取消收藏" : "收藏")
    star.toolTip = saved ? "取消收藏  ⌘D" : "收藏  ⌘D"
    star.contentTintColor = saved ? teal : .secondaryLabelColor
    star.isHidden = term.isEmpty || term.utf16.count > 200
  }
  @objc func toggleFavorite() { desk.favorite(term) }
  func openQuery(_ q: String) {
    preferences?.orderOut(nil)
    field.stringValue = q
    show()
    search(true)
  }
  @objc(lookupSelection:userData:error:)
  func lookupSelection(
    _ board: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>
  ) {
    guard
      let value = board.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines),
      !value.isEmpty, value.utf16.count <= 200
    else {
      error.pointee = "请选中 1 至 200 个字符"
      return
    }
    openQuery(value)
  }
  func commit() {
    if let query = lastSuccess, query == term { desk.remember(query) }
  }
  func syncFooter() {
    hint.stringValue = shortcut + "  呼出      Esc  收起      ⌘ L  重新输入"
    if firstUnit != nil { hint.stringValue += "      ⌘ ↩  复制首项" }
    refresh.isHidden = !currencyMode
    sourceLink.isHidden = !currencyMode
    if currencyMode {
      hint.stringValue = desk.rateMessage.isEmpty ? "按参考汇率折算，仅供参考" : desk.rateMessage
      refresh.isEnabled = !desk.downloading
      refresh.title = desk.downloading ? "更新中…" : "更新汇率"
    }
  }
  @objc func clicked(_ b: NSButton) {
    if NSApp.currentEvent?.type == .rightMouseUp
      || NSApp.currentEvent?.modifierFlags.contains(.control) == true
    {
      menu(b)
    } else {
      toggle()
    }
  }
  @objc func menu(_ b: NSButton) {
    let m = NSMenu()
    func item(_ title: String, _ sel: Selector) -> NSMenuItem {
      let i = NSMenuItem(title: title, action: sel, keyEquivalent: "")
      i.target = self
      m.addItem(i)
      return i
    }
    _ = item("随手查词     " + shortcut, #selector(show))
    _ = item("我的收藏", #selector(favorites))
    _ = item("查询历史", #selector(history))
    _ = item("设置与快捷键      ⌘ ,", #selector(general))
    _ = item("使用说明", #selector(help))
    _ = item("隐私政策", #selector(policy))
    m.addItem(.separator())
    _ = item("打开系统《词典》", #selector(openBook))
    m.addItem(.separator())
    let login = item("登录时自动启动", #selector(toggleLogin))
    login.state = SMAppService.mainApp.status == .enabled ? .on : .off
    m.addItem(.separator())
    _ = item("退出随手查词", #selector(quit))
    m.popUp(positioning: nil, at: NSPoint(x: 0, y: b.isFlipped ? b.bounds.height : 0), in: b)
  }
  @objc func quit() { NSApp.terminate(nil) }
  @objc func toggleLogin() {
    let svc = SMAppService.mainApp
    defer { desk.login = svc.status == .enabled }
    do {
      if svc.status == .enabled {
        try svc.unregister()
      } else if svc.status == .requiresApproval {
        SMAppService.openSystemSettingsLoginItems()
      } else {
        try svc.register()
        if svc.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
      }
    } catch {
      let alert = NSAlert()
      alert.messageText = "未能更改登录项"
      alert.informativeText = "可以在「系统设置」的「登录项与扩展」中添加或移除随手查词。"
      alert.runModal()
    }
  }
  func toggle() { if panel.isVisible && panel.isKeyWindow { hide() } else { show() } }
  func focus() {
    panel.makeFirstResponder(field)
    field.selectText(nil)
  }
  @objc func show() {
    if !NSApp.isActive { oldApp = NSWorkspace.shared.frontmostApplication }
    let screen =
      NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main!
    let f = screen.visibleFrame
    top = round(f.maxY - max(16, min(f.height * 0.24, f.height - 508)))
    panel.setFrameTopLeftPoint(NSPoint(x: round(f.midX - width / 2), y: top))
    NSApp.activate(ignoringOtherApps: true)
    panel.makeKeyAndOrderFront(nil)
    focus()
  }
  func hide(_ restore: Bool = true) {
    guard panel.isVisible else { return }
    commit()
    let previous = oldApp
    oldApp = nil
    panel.orderOut(nil)
    if restore, NSApp.isActive, let a = previous,
      a.processIdentifier != ProcessInfo.processInfo.processIdentifier
    {
      a.activate(options: [])
    }
  }
  func windowDidResignKey(_ notification: Notification) {
    DispatchQueue.main.async {
      if !self.panel.isKeyWindow && self.panel.isVisible { self.hide(false) }
    }
  }
  func button(_ symbol: String, _ title: String, _ action: Selector, _ frame: NSRect) -> NSButton {
    let b = NSButton(title: "", target: self, action: action)
    b.frame = frame
    b.isBordered = false
    b.toolTip = title
    b.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)?
      .withSymbolConfiguration(.init(pointSize: 16, weight: .medium))
    b.contentTintColor = .secondaryLabelColor
    canvas.addSubview(b)
    return b
  }
  func setup() {
    panel = Window(
      contentRect: NSRect(x: 0, y: 0, width: width, height: 167),
      styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    panel.title = "随手查词"
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = true
    panel.isReleasedWhenClosed = false
    panel.level = .floating
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
    panel.hidesOnDeactivate = false
    panel.delegate = self
    panel.isMovableByWindowBackground = true
    canvas.wantsLayer = true
    canvas.layer?.cornerRadius = 20
    canvas.layer?.cornerCurve = .continuous
    canvas.layer?.masksToBounds = true
    let bg = NSVisualEffectView(frame: panel.contentView!.bounds)
    bg.material = .popover
    bg.state = .active
    bg.autoresizingMask = [.width, .height]
    canvas.frame = bg.frame
    canvas.addSubview(bg)
    panel.contentView = canvas
    let lens = NSImageView(frame: NSRect(x: 23, y: 21, width: 26, height: 26))
    lens.image = NSImage(systemSymbolName: "magnifyingglass", accessibilityDescription: "查词")?
      .withSymbolConfiguration(.init(pointSize: 21, weight: .medium))
    lens.contentTintColor = teal
    canvas.addSubview(lens)
    field.frame = NSRect(x: 61, y: 17, width: 365, height: 36)
    field.isBordered = false
    field.drawsBackground = false
    field.focusRingType = .none
    field.placeholderString = "查词、换算或输入算式"
    field.font = .systemFont(ofSize: 24, weight: .regular)
    field.cell?.usesSingleLineMode = true
    field.cell?.isScrollable = true
    field.delegate = self
    field.setAccessibilityLabel("查词、换算或输入算式")
    canvas.addSubview(field)
    clear = button(
      "xmark.circle.fill", "清空", #selector(reset), NSRect(x: 426, y: 18, width: 30, height: 32))
    star = button(
      "star", "收藏", #selector(toggleFavorite), NSRect(x: 461, y: 17, width: 32, height: 34))
    _ = button(
      "books.vertical", "收藏与历史", #selector(favorites), NSRect(x: 502, y: 17, width: 33, height: 34))
    _ = button(
      "ellipsis.circle", "设置和退出", #selector(menu(_:)), NSRect(x: 545, y: 17, width: 36, height: 34))
    let line = NSBox(frame: NSRect(x: 22, y: 67, width: 556, height: 1))
    line.boxType = .separator
    canvas.addSubview(line)
    caption.frame = NSRect(x: 24, y: 82, width: 545, height: 23)
    caption.font = .systemFont(ofSize: 13, weight: .medium)
    caption.textColor = .secondaryLabelColor
    canvas.addSubview(caption)
    for (i, info) in [
      ("character.book.closed", "中英查词", "serendipity"), ("ruler", "单位换算", "150 磅转公斤"),
      ("plus.forwardslash.minus", "快速计算", "(128 + 72) × 85%"), ("banknote", "参考汇率", "100 美元"),
    ].enumerated() {
      let b = ExampleButton(index: i, info: info)
      b.target = self
      b.action = #selector(example(_:))
      canvas.addSubview(b)
      examples.append(b)
    }
    refresh = NSButton(title: "更新汇率", target: self, action: #selector(refreshFX))
    sourceLink = NSButton(title: "欧洲央行免费数据 ↗", target: self, action: #selector(showSource))
    for b in [refresh!, sourceLink!] {
      b.isBordered = false
      b.contentTintColor = teal
      b.font = .systemFont(ofSize: 12, weight: .medium)
      canvas.addSubview(b)
    }
    scroll.hasVerticalScroller = true
    scroll.autohidesScrollers = true
    scroll.drawsBackground = false
    scroll.borderType = .noBorder
    text.isEditable = false
    text.isSelectable = true
    text.drawsBackground = false
    text.isVerticallyResizable = true
    text.isHorizontallyResizable = false
    text.textContainerInset = NSSize(width: 0, height: 2)
    text.textContainer?.lineFragmentPadding = 0
    text.textContainer?.widthTracksTextView = true
    text.autoresizingMask = .width
    text.minSize = NSSize(width: 0, height: 0)
    text.maxSize = NSSize(width: width, height: CGFloat.greatestFiniteMagnitude)
    scroll.documentView = text
    canvas.addSubview(scroll)
    conversions.hasVerticalScroller = true
    conversions.autohidesScrollers = true
    conversions.drawsBackground = false
    conversions.borderType = .noBorder
    conversions.documentView = rows
    canvas.addSubview(conversions)
    actionHint.font = .systemFont(ofSize: 12, weight: .medium)
    actionHint.alignment = .right
    actionHint.textColor = teal
    actionHint.frame = NSRect(x: 335, y: 82, width: 239, height: 22)
    canvas.addSubview(actionHint)
    rule.boxType = .separator
    canvas.addSubview(rule)
    hint.font = .systemFont(ofSize: 12)
    hint.textColor = .secondaryLabelColor
    canvas.addSubview(hint)
    speak = button("speaker.wave.2", "朗读单词", #selector(pronounce), .zero)
    book = NSButton(title: "系统词典  ↗", target: self, action: #selector(openBook))
    book.isBordered = false
    book.font = .systemFont(ofSize: 13, weight: .medium)
    book.contentTintColor = teal
    book.toolTip = "查看其他释义  ⌘↩"
    canvas.addSubview(book)
  }
  @objc func example(_ b: NSButton) {
    field.stringValue = (b as? ExampleButton)?.sample ?? b.title
    focus()
    search(true)
  }
  @objc func reset() {
    field.stringValue = ""
    focus()
    search(true)
  }
  @objc func openBook() {
    let query =
      String((activeQuery == nil ? term : "").prefix(200)).addingPercentEncoding(
        withAllowedCharacters: .alphanumerics) ?? ""
    hide(false)
    if !query.isEmpty, let url = URL(string: "dict://" + query), NSWorkspace.shared.open(url) {
      return
    }
    NSWorkspace.shared.openApplication(
      at: URL(fileURLWithPath: "/System/Applications/Dictionary.app"), configuration: .init())
  }
  @objc func pronounce() {
    guard !term.isEmpty else { return }
    speaker.stopSpeaking(at: .immediate)
    let u = AVSpeechUtterance(string: term)
    u.voice = AVSpeechSynthesisVoice(
      language: term.range(of: "\\p{Han}", options: .regularExpression) == nil ? "en-US" : "zh-CN")
    u.rate = 0.43
    speaker.speak(u)
  }
  func controlTextDidChange(_ obj: Notification) {
    search(false)
  }
  func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector)
    -> Bool
  {
    if commandSelector == #selector(NSResponder.insertNewline(_:)) {
      search(true)
      return true
    }
    if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
      hide()
      return true
    }
    return false
  }
  @objc func copyResult(_ sender: UnitButton) {
    guard activeQuery == term, sender.superview === rows else { return }
    commit()
    let store = NSPasteboard.general
    store.clearContents()
    guard store.setString(sender.item.value, forType: .string) else { return }
    copyReset?.cancel()
    let original = copyInstructions
    actionHint.stringValue = "已复制  " + sender.item.value
    let job = DispatchWorkItem { self.actionHint.stringValue = original }
    copyReset = job
    DispatchQueue.main.asyncAfter(deadline: .now() + 1.25, execute: job)
  }
  var copyInstructions: String { rows.subviews.count > 6 ? "点击复制   ·   向下滚动查看更多" : "点击结果复制" }
  func search(_ now: Bool) {
    revision += 1
    let id = revision
    let query = term
    pending?.cancel()
    clear.isHidden = field.stringValue.isEmpty
    updateStar()
    if query.isEmpty {
      render(nil)
      return
    }
    if query.utf16.count > 200 {
      render(nil, Conversion("输入过长，请缩短至 200 个字符以内"))
      return
    }
    let table = desk.rates
    let job = DispatchWorkItem {
      let fx = Rates.parse(query, table: table)
      let units = fx ?? Calculator.parse(query) ?? Converter.parse(query)
      let d = units == nil ? definition(query) : nil
      DispatchQueue.main.async {
        if self.revision == id && self.term == query
          && (self.field.currentEditor() as? NSTextView)?.hasMarkedText() != true
        {
          self.render(d, units, fx != nil)
          if now && self.panel.isVisible { self.commit() }
        }
      }
    }
    pending = job
    worker.asyncAfter(deadline: .now() + (now ? 0 : 0.14), execute: job)
  }
  func render(_ result: String?, _ units: Conversion? = nil, _ fx: Bool = false) {
    currencyMode = fx
    lastSuccess = result != nil || units?.rows.isEmpty == false ? term : nil
    updateStar()
    copyReset?.cancel()
    firstUnit = nil
    activeQuery = units == nil ? nil : term
    book.isHidden = units != nil
    conversions.isHidden = true
    actionHint.isHidden = true
    caption.frame.size.width = 545
    caption.lineBreakMode = .byTruncatingTail
    rows.subviews.forEach { $0.removeFromSuperview() }
    let empty = term.isEmpty
    clear.isHidden = field.stringValue.isEmpty
    examples.forEach { $0.isHidden = !empty }
    caption.isHidden = result != nil || empty
    speak.isHidden = empty || term.utf16.count > 200
    scroll.isHidden = result == nil
    caption.stringValue =
      empty ? "试试" : (term.utf16.count > 200 ? "请缩短为单词、成语或短语。" : "本机未找到这个词。可换个写法，或打开系统词典查看更多词库。")
    var footer: CGFloat = empty ? 263 : 120
    if let c = units {
      caption.stringValue = c.title
      speak.isHidden = true
      if !c.rows.isEmpty {
        caption.frame.size.width = 310
        let listHeight = CGFloat(c.rows.count * 44)
        conversions.isHidden = false
        conversions.frame = NSRect(x: 14, y: 107, width: 572, height: min(264, listHeight))
        rows.frame = NSRect(x: 0, y: 0, width: conversions.contentSize.width, height: listHeight)
        for (idx, item) in c.rows.enumerated() {
          let b = UnitButton(item: item, index: idx, width: rows.frame.width - 4)
          b.target = self
          b.action = #selector(copyResult(_:))
          rows.addSubview(b)
          if idx == 0 { firstUnit = b }
        }
        rows.scroll(.zero)
        actionHint.stringValue = copyInstructions
        actionHint.isHidden = false
        footer = conversions.frame.maxY + 10
      }
    } else if let raw = result {
      let d = raw.replacingOccurrences(of: "▸", with: "\n▸  ").replacingOccurrences(
        of: " +(?=[①-⑳]|[A-Z]\\. )", with: "\n", options: .regularExpression)
      let style = NSMutableParagraphStyle()
      style.lineSpacing = 5
      style.paragraphSpacing = 5
      let attr = NSMutableAttributedString(
        string: d,
        attributes: [
          .font: NSFont.systemFont(ofSize: 17), .foregroundColor: NSColor.labelColor,
          .paragraphStyle: style,
        ])
      let head = d.prefix(while: { !$0.isWhitespace && $0 != "|" })
      if !head.isEmpty && head.count < 42 {
        attr.addAttributes(
          [.font: NSFont.systemFont(ofSize: 20, weight: .semibold), .foregroundColor: teal],
          range: NSRange(location: 0, length: head.utf16.count))
      }
      scroll.frame = NSRect(x: 25, y: 82, width: 554, height: 100)
      text.frame = NSRect(x: 0, y: 0, width: scroll.contentSize.width, height: 100)
      text.textStorage?.setAttributedString(attr)
      text.layoutManager!.ensureLayout(for: text.textContainer!)
      let h = min(
        345, max(51, ceil(text.layoutManager!.usedRect(for: text.textContainer!).height) + 12))
      scroll.frame.size.height = h
      text.scrollToBeginningOfDocument(nil)
      footer = 82 + h + 9
    }
    rule.frame = NSRect(x: 22, y: footer, width: 556, height: 1)
    syncFooter()
    hint.frame = NSRect(
      x: 24, y: footer + 13, width: fx ? 308 : (units == nil ? 400 : 552), height: 20)
    sourceLink.frame = NSRect(x: 339, y: footer + 7, width: 139, height: 30)
    refresh.frame = NSRect(x: 494, y: footer + 7, width: 84, height: 30)
    speak.frame = NSRect(x: 444, y: footer + 6, width: 38, height: 32)
    book.frame = NSRect(x: 487, y: footer + 6, width: 92, height: 32)
    let h = footer + 45
    var f = panel.frame
    f.origin.y = f.maxY - h
    f.size.height = h
    panel.setFrame(f, display: true)
    panel.invalidateShadow()
  }
}
let application = NSApplication.shared
let controller = App()
application.delegate = controller
application.run()
