import Foundation

struct Rates {
  static let source = URL(
    string:
      "https://www.ecb.europa.eu/stats/policy_and_exchange_rates/euro_reference_exchange_rates/html/index.en.html"
  )!
  static let feed = URL(string: "https://www.ecb.europa.eu/stats/eurofxref/eurofxref-daily.xml")!
  let date: String
  let quotes: [String: Double]
  private final class Reader: NSObject, XMLParserDelegate {
    var day = "", quotes = ["EUR": 1.0]
    func parser(
      _ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
      qualifiedName: String?, attributes a: [String: String]
    ) {
      guard name == "Cube" else { return }
      if let d = a["time"] {
        guard day.isEmpty else {
          parser.abortParsing()
          return
        }
        day = d
      }
      if let code = a["currency"], let rate = Double(a["rate"] ?? ""), rate.isFinite, rate > 0,
        code.count == 3, quotes[code] == nil
      {
        quotes[code] = rate
      }
    }
  }
  init?(_ data: Data) {
    guard data.count < 64000, let xml = String(data: data, encoding: .utf8),
      !xml.contains("<!DOCTYPE")
    else { return nil }
    let reader = Reader()
    let parser = XMLParser(data: data)
    parser.shouldResolveExternalEntities = false
    parser.delegate = reader
    guard parser.parse(),
      reader.day.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil,
      reader.quotes.count >= 20,
      ["USD", "CNY", "HKD", "JPY", "GBP"].allSatisfy({ reader.quotes[$0] != nil })
    else { return nil }
    date = reader.day
    quotes = reader.quotes
  }
  static func load(_ defaults: UserDefaults) -> Rates? {
    let file = Bundle.main.url(forResource: "eurofxref-daily", withExtension: "xml")
    return [file.flatMap { try? Data(contentsOf: $0) }, defaults.data(forKey: "exchange")]
      .compactMap { $0.flatMap(Rates.init) }.max { $0.date < $1.date }
  }
  static func fetch(completion: @escaping (Data?) -> Void) {
    let cfg = URLSessionConfiguration.ephemeral
    cfg.httpCookieStorage = nil
    cfg.urlCache = nil
    cfg.timeoutIntervalForRequest = 12
    cfg.timeoutIntervalForResource = 20
    let session = URLSession(configuration: cfg)
    session.dataTask(with: feed) { data, response, error in
      let valid =
        error == nil && (response as? HTTPURLResponse)?.statusCode == 200
        && response?.url?.host == feed.host
      DispatchQueue.main.async { completion(valid ? data : nil) }
    }.resume()
    session.finishTasksAndInvalidate()
  }
  static let currencies = [
    "CNY 人民币 RMB 元 人民币元 块 ￥ ¥", "USD 美元 美金 美刀 刀 $ dollars dollar", "EUR 欧元 欧 €", "JPY 日元 日币 日圆",
    "GBP 英镑 镑 £", "HKD 港币 港元",
    "AUD 澳元 澳币", "CAD 加元 加币", "SGD 新加坡元 新币 新元", "KRW 韩元 韩币 ₩", "CHF 瑞士法郎 瑞郎", "THB 泰铢",
    "NZD 新西兰元 纽币", "MYR 马来西亚林吉特 马币", "INR 印度卢比", "SEK 瑞典克朗", "NOK 挪威克朗", "DKK 丹麦克朗", "PLN 波兰兹罗提",
    "CZK 捷克克朗", "HUF 匈牙利福林", "ISK 冰岛克朗", "RON 罗马尼亚列伊", "TRY 土耳其里拉", "BRL 巴西雷亚尔", "IDR 印尼盾",
    "ILS 以色列新谢克尔", "MXN 墨西哥比索", "PHP 菲律宾比索", "ZAR 南非兰特",
  ].map { $0.split(separator: " ").map(String.init) }
  static func currency(_ raw: String) -> [String]? {
    let s = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    return currencies.first { $0.contains(where: { $0.uppercased() == s }) }
  }
  static func parse(_ query: String, table: Rates?) -> Conversion? {
    guard query.utf16.count <= 200 else { return nil }
    var s = Converter.normalize(query)
    if let c = s.first, "$€¥£₩".contains(c) {
      let digits = String(s.dropFirst()).trimmingCharacters(in: .whitespaces) as NSString
      guard
        let n = Converter.number.firstMatch(
          in: digits as String, range: NSRange(location: 0, length: digits.length))
      else { return nil }
      s =
        digits.substring(with: n.range(at: 1)) + String(c) + " "
        + digits.substring(with: n.range(at: 2))
    }
    let source = s as NSString
    guard
      let m = Converter.number.firstMatch(
        in: s, range: NSRange(location: 0, length: source.length)),
      var amount = Double(
        source.substring(with: m.range(at: 1)).replacingOccurrences(of: ",", with: ""))
    else { return nil }
    var rest = source.substring(with: m.range(at: 2)).trimmingCharacters(
      in: CharacterSet(charactersIn: "?？ "))
    if rest.first == "万" {
      rest.removeFirst()
      amount *= 10000
    }
    if rest.first == "亿" {
      rest.removeFirst()
      amount *= 100_000_000
    }
    var destination: String?
    if let sep = Converter.separator.firstMatch(
      in: rest, range: NSRange(location: 0, length: rest.utf16.count))
    {
      destination = (rest as NSString).substring(from: NSMaxRange(sep.range))
      rest = (rest as NSString).substring(to: sep.range.location)
    }
    guard let from = currency(rest) else { return nil }
    guard amount.isFinite, abs(amount) < 1e14 else { return Conversion("金额超出范围") }
    guard let table = table, let base = table.quotes[from[0]] else {
      return Conversion("缺少该币种的参考汇率，请尝试更新")
    }
    let targets: [[String]]
    if let d = destination, !d.isEmpty {
      guard let target = currency(d), table.quotes[target[0]] != nil else {
        return Conversion("未找到目标币种，请试试 100 美元转人民币")
      }
      targets = [target]
    } else {
      targets = currencies.filter { $0[0] != from[0] }
    }
    let rows = targets.compactMap { dest -> Conversion.Row? in
      guard let q = table.quotes[dest[0]] else { return nil }
      let value = amount / base * q
      let str =
        abs(value) < 0.01 && value != 0
        ? String(format: "%.6g", value) : String(format: "%.2f", value)
      return .init(number: str, unit: Measure(dest[0], dest[1], 1))
    }
    return Conversion("汇率估算   ·   " + from[1] + "   ·   " + table.date, rows)
  }
}
