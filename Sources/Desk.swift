import Carbon.HIToolbox
import Cocoa
import ServiceManagement
import SwiftUI

enum Pane: String, CaseIterable {
  case general = "通用"
  case favorites = "收藏"
  case history = "历史"
  case help = "使用说明"
  case privacy = "隐私"
}
final class Desk: ObservableObject {
  static let keys = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789").map(String.init)
  static let codes: [UInt32] = [
    0, 11, 8, 2, 14, 3, 5, 4, 34, 38, 40, 37, 46, 45, 31, 35, 12, 15, 1, 17, 32, 9, 13, 7, 16, 6,
    29, 18, 19, 20, 21, 23, 22, 26, 28, 25,
  ]
  static let modifiers = [
    "⌥ Option", "⌃ ⌥ Control + Option", "⇧ ⌘ Shift + Command", "⌥ ⌘ Option + Command",
    "⌃ ⇧ Control + Shift",
  ]
  static let flags = [
    optionKey, controlKey | optionKey, shiftKey | cmdKey, optionKey | cmdKey, controlKey | shiftKey,
  ]
  let store: UserDefaults
  @Published var tab = Pane.general
  @Published var favorites: [String]
  @Published var history: [String]
  @Published var savesHistory: Bool { didSet { store.set(savesHistory, forKey: "savesHistory") } }
  @Published var shortcutName = "菜单栏"
  @Published var letter: String
  @Published var modifier: Int
  @Published var keyNotice = ""
  @Published var rates: Rates?
  @Published var downloading = false
  @Published var rateMessage = ""
  @Published var login = SMAppService.mainApp.status == .enabled
  weak var owner: App?
  init(store: UserDefaults = .standard) {
    self.store = store
    favorites = store.stringArray(forKey: "favorites") ?? []
    history = store.stringArray(forKey: "history") ?? []
    savesHistory = store.bool(forKey: "savesHistory")
    rates = Rates.load(store)
    let key = store.string(forKey: "key") ?? "D"
    letter = Self.keys.contains(key) ? key : "D"
    let mask = store.integer(forKey: "modifier")
    modifier = Self.flags.indices.contains(mask) ? mask : 0
  }
  func favorite(_ q: String) {
    if favorites.contains(q) {
      favorites.removeAll { $0 == q }
    } else if !q.isEmpty && q.utf16.count <= 200 {
      favorites.insert(q, at: 0)
    }
    store.set(favorites, forKey: "favorites")
    owner?.updateStar()
  }
  func remember(_ q: String) {
    guard savesHistory, !q.isEmpty, q.utf16.count <= 200, history.first != q else { return }
    history.removeAll { $0 == q }
    history.insert(q, at: 0)
    history = Array(history.prefix(50))
    store.set(history, forKey: "history")
  }
  func forget(_ q: String? = nil) {
    if let q = q { history.removeAll { $0 == q } } else { history = [] }
    store.set(history, forKey: "history")
  }
  func updateRates() {
    guard !downloading else { return }
    downloading = true
    rateMessage = "正在获取欧洲央行参考汇率…"
    owner?.syncFooter()
    Rates.fetch { [weak self] data in
      guard let self = self else { return }
      self.downloading = false
      if let data = data, let next = Rates(data), next.date >= (self.rates?.date ?? "") {
        self.rateMessage = self.rates?.date == next.date ? "已是最新公布数据" : "已更新至 " + next.date
        self.store.set(data, forKey: "exchange")
        self.rates = next
      } else {
        self.rateMessage = "未能更新，保留已有数据"
      }
      self.owner?.syncFooter()
      if self.owner?.currencyMode == true { self.owner?.search(true) }
      let message = self.rateMessage
      DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
        if self.rateMessage == message {
          self.rateMessage = ""
          self.owner?.syncFooter()
        }
      }
    }
  }
}
struct Preferences: View {
  @ObservedObject var desk: Desk
  @State private var filter = ""
  @State private var confirm = false
  private let accent = Color(nsColor: teal)
  var body: some View {
    VStack(spacing: 14) {
      HStack(spacing: 4) {
        ForEach(Pane.allCases, id: \.self) { section in
          Button {
            desk.tab = section
          } label: {
            Text(section.rawValue).font(.system(size: 14, weight: .medium))
              .foregroundStyle(desk.tab == section ? accent : Color.primary)
              .frame(maxWidth: .infinity).frame(height: 30)
              .background(
                desk.tab == section ? accent.opacity(0.16) : Color.clear,
                in: RoundedRectangle(cornerRadius: 8)
              )
              .contentShape(Rectangle())
          }.buttonStyle(.plain).accessibilityAddTraits(desk.tab == section ? .isSelected : [])
        }
      }.padding(.horizontal, 20).padding(.top, 16)
      Group {
        switch desk.tab {
        case .general: general
        case .favorites, .history: library
        case .help: help
        case .privacy: privacy
        }
      }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .frame(width: 554, height: 470).background(Color(nsColor: .windowBackgroundColor)).tint(accent)
    .onChange(of: desk.tab) { _, _ in filter = "" }
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification))
    { _ in desk.login = SMAppService.mainApp.status == .enabled }
  }
  private var general: some View {
    Form {
      Section("全局快捷键   ·   当前 " + desk.shortcutName) {
        HStack {
          Picker("组合键", selection: $desk.modifier) {
            ForEach(Desk.modifiers.indices, id: \.self) { Text(Desk.modifiers[$0]).tag($0) }
          }.labelsHidden().frame(width: 238)
          Picker("按键", selection: $desk.letter) {
            ForEach(Desk.keys, id: \.self) { Text($0).tag($0) }
          }.labelsHidden().frame(width: 68)
          Spacer()
          Button("应用") { desk.owner?.applyShortcut() }.buttonStyle(.borderedProminent)
        }
        if !desk.keyNotice.isEmpty {
          Text(desk.keyNotice).font(.callout).foregroundStyle(.secondary)
        }
      }
      Section {
        Toggle(
          "登录时自动启动", isOn: Binding(get: { desk.login }, set: { _ in desk.owner?.toggleLogin() }))
        Toggle("在本机保存最近 50 条查询", isOn: $desk.savesHistory)
      }
      Section("汇率   ·   " + (desk.rates?.date ?? "暂无数据")) {
        HStack {
          Link("欧洲央行免费数据 ↗", destination: Rates.source)
          Spacer()
          Button(desk.downloading ? "正在更新…" : "更新汇率") { desk.updateRates() }.disabled(
            desk.downloading)
        }
        Text(desk.rateMessage.isEmpty ? "仅手动更新时联网。按参考汇率交叉计算，结果仅供参考。" : desk.rateMessage).font(
          .callout
        ).foregroundStyle(.secondary)
      }
    }.formStyle(.grouped)
  }
  private var library: some View {
    let saved = desk.tab == .favorites
    let list = saved ? desk.favorites : desk.history
    let matching = list.filter { filter.isEmpty || $0.localizedCaseInsensitiveContains(filter) }
    return VStack(spacing: 12) {
      HStack {
        TextField("筛选" + desk.tab.rawValue, text: $filter).textFieldStyle(.roundedBorder)
        if !saved { Button("清空历史") { confirm = true }.disabled(list.isEmpty) }
      }.padding(.horizontal, 22)
      if !saved {
        Toggle("在本机保存最近 50 条查询", isOn: $desk.savesHistory).frame(
          maxWidth: .infinity, alignment: .leading
        ).padding(.horizontal, 24)
      }
      if matching.isEmpty {
        ContentUnavailableView(
          list.isEmpty ? (saved ? "还没有收藏" : "暂无记录") : "没有匹配项",
          systemImage: saved ? "star" : "clock",
          description: Text(
            list.isEmpty
              ? (saved ? "在浮窗点星标或按 ⌘D，收藏词条、算式或换算。" : "开启记录后，按回车、复制结果或收起浮窗时保存查询。") : "试试其他关键词。"))
      } else {
        List(matching, id: \.self) { q in
          HStack {
            Button {
              desk.owner?.openQuery(q)
            } label: {
              Text(q).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading).contentShape(
                Rectangle())
            }.buttonStyle(.plain)
            Button {
              desk.favorite(q)
            } label: {
              Image(systemName: desk.favorites.contains(q) ? "star.fill" : "star")
            }.buttonStyle(.borderless).help("切换收藏")
            if !saved {
              Button {
                desk.forget(q)
              } label: {
                Image(systemName: "xmark.circle")
              }.buttonStyle(.borderless).help("删除记录")
            }
          }.padding(.vertical, 6)
        }.listStyle(.inset)
      }
    }.alert("清空本机查询记录？", isPresented: $confirm) {
      Button("取消", role: .cancel) {}
      Button("清空", role: .destructive) { desk.forget() }
    } message: {
      Text("收藏不会被删除。")
    }
  }
  private var help: some View {
    Form {
      Section("点示例可直接试用") {
        ForEach(["海阔天空", "serendipity", "150 磅转公斤", "(128 + 72) × 85%", "100 美元转人民币"], id: \.self) {
          q in
          Button {
            desk.owner?.openQuery(q)
          } label: {
            HStack {
              Text(q)
              Spacer()
              Image(systemName: "arrow.up.left")
            }
          }.buttonStyle(.borderless)
        }
      }
      Section("常用操作") {
        Text("按 ⌥D 呼出浮窗，或点菜单栏的书本图标。若快捷键冲突，请到「通用」重新设置。")
        Text("选中文字后，在右键菜单的「服务」中选「用随手查词查询」。部分应用不支持服务。")
        Text("⌘L 重新输入，⌘D 收藏，⌘↩ 复制首项或打开系统词典，Esc 收起。百分数按除以 100 计算。")
        Text("查词使用本机词库。缺少释义时，请在系统《词典》的设置中启用相应词库。")
      }
    }.formStyle(.grouped)
  }
  private var privacy: some View {
    Form {
      let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
      Section("随手查词  \(version)   ·   隐私政策") {
        Text("无需注册，不含广告、分析或追踪工具。开发者不接收你的查询内容。查词调用系统词库，朗读使用系统语音。单位换算、算式与汇率计算在本机完成。")
        Text("仅在你选择系统服务时接收选中文字。仅在你复制结果时写入通用剪贴板。打开系统词典时，相应词条会交给该应用处理。")
        Text("收藏和偏好保存在本机。历史默认关闭，开启后最多保存 50 条。关闭记录不会自动清除已有历史。可在对应栏目删除。")
      }
      Section("外部连接") {
        Text("仅点更新时向欧洲央行请求整份汇率表，缓存到本机。请求不包含金额、币种或查询词。对方可接收 IP 地址等常规连接信息。外部链接由浏览器打开。")
        Link(
          "欧洲央行隐私说明 ↗",
          destination: URL(
            string:
              "https://www.ecb.europa.eu/services/data-protection/privacy-statements/html/index.en.html"
          )!)
      }
    }.formStyle(.grouped)
  }
}
