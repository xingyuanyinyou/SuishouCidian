import Foundation

struct Measure {
  let symbol: String, name: String, factor: Double, offset: Double
  let aliases: [String], preferred: [String]
  init(
    _ symbol: String, _ name: String, _ factor: Double, _ aliases: String = "",
    _ preferred: String = "", offset: Double = 0
  ) {
    self.symbol = symbol
    self.name = name
    self.factor = factor
    self.offset = offset
    self.aliases = [name, symbol] + aliases.split(separator: "|").map(String.init)
    self.preferred = preferred.split(separator: " ").map(String.init)
  }
}
struct Family {
  let name: String, units: [Measure]
  init(_ name: String, _ units: [Measure]) {
    self.name = name
    self.units = units
  }
}
struct Conversion {
  struct Row {
    let number: String, unit: Measure
    var value: String { unit.symbol.isEmpty ? number : number + " " + unit.symbol }
  }
  let title: String, rows: [Row]
  init(_ title: String, _ rows: [Row] = []) {
    self.title = title
    self.rows = rows
  }
}

enum Converter {
  static let families: [Family] = [
    Family(
      "长度",
      [
        .init("m", "米", 1, "公尺|meter|meters|metre|metres", "cm ft km mm in"),
        .init("km", "千米", 1000, "公里|kilometer|kilometers|kilometre|kilometres", "m mi 里 nmi ft"),
        .init("cm", "厘米", 0.01, "公分|centimeter|centimeters|centimetre|centimetres", "in m mm ft"),
        .init("mm", "毫米", 0.001, "公厘|millimeter|millimeters|millimetre|millimetres", "cm in m μm"),
        .init("in", "英寸", 0.0254, "寸(英制)|inch|inches|\"|″|”|吋", "cm mm ft m"),
        .init("ft", "英尺", 0.3048, "呎|foot|feet|'|′|’", "m cm in yd"),
        .init("mi", "英里", 1609.344, "mile|miles|哩", "km m ft nmi"),
        .init("yd", "码", 0.9144, "yard|yards|码(英制)", "m cm ft in"),
        .init("nmi", "海里", 1852, "nauticalmile|nauticalmiles", "km mi m"),
        .init("里", "市里", 500, "华里", "km m mi"),
        .init("尺", "市尺", 1.0 / 3, "", "cm m 寸"),
        .init("寸", "市寸", 1.0 / 30, "", "cm mm 尺"),
        .init("μm", "微米", 1e-6, "um|micron|microns|micrometer|micrometers", "mm nm m"),
        .init("nm", "纳米", 1e-9, "nanometer|nanometers", "μm mm m"),
      ]),
    Family(
      "重量",
      [
        .init("kg", "千克", 1, "公斤|kilogram|kilograms|kilo|kilos|kgs", "斤 lb g 两 t"),
        .init("斤", "市斤", 0.5, "", "kg g 两 lb"),
        .init("g", "克", 0.001, "gram|grams|公克", "kg 斤 两 oz mg"),
        .init("lb", "磅", 0.45359237, "lbs|pound|pounds|英磅", "kg 斤 g oz"),
        .init("两", "市两", 0.05, "", "g 斤 kg oz"),
        .init("oz", "盎司", 0.028349523125, "ounce|ounces|常衡盎司", "g kg lb 两"),
        .init("t", "公吨", 1000, "吨|tonne|tonnes|metricton|metrictons", "kg 斤 lb g"),
        .init("US ton", "美制短吨", 907.18474, "ton|tons|美吨|短吨|shortton|shorttons", "kg t lb"),
        .init("mg", "毫克", 1e-6, "milligram|milligrams", "g μg kg"),
        .init("μg", "微克", 1e-9, "ug|mcg|microgram|micrograms", "mg g kg"),
        .init("ct", "克拉", 0.0002, "carat|carats", "g mg kg"),
      ]),
    Family(
      "温度",
      [
        .init("°C", "摄氏度", 1, "c|摄氏|度|celsius|degc"),
        .init("°F", "华氏度", 5.0 / 9, "f|华氏|fahrenheit|degf", offset: 32),
        .init("K", "开尔文", 1, "开|kelvin", offset: 273.15),
      ]),
    Family(
      "面积",
      [
        .init(
          "m²", "平方米", 1, "平米|平方公尺|平方|平|sqm|sq.m|squaremeters|squaremeter|squaremetres|squaremetre",
          "ft² 亩 ha km² cm²"),
        .init("ft²", "平方英尺", 0.09290304, "sqft|sq.ft|平方呎|平方尺(英制)|squarefeet|squarefoot", "m² 亩 ac"),
        .init("亩", "市亩", 2000.0 / 3, "", "m² ha km² ac"),
        .init("ha", "公顷", 10000, "hm2|hectare|hectares", "亩 m² km² ac"),
        .init("km²", "平方千米", 1e6, "平方公里|sqkm|squarekilometers|squarekilometres", "m² ha 亩 mi²"),
        .init("ac", "英亩", 4046.8564224, "acre|acres", "m² 亩 ha ft²"),
        .init("cm²", "平方厘米", 1e-4, "平方公分|sqcm", "m² mm² in²"),
        .init("mm²", "平方毫米", 1e-6, "sqmm", "cm² m² in²"),
        .init("in²", "平方英寸", 0.00064516, "sqin", "cm² mm² m²"),
        .init("mi²", "平方英里", 2589988.110336, "sqmi|squaremiles", "km² ha m²"),
      ]),
    Family(
      "体积",
      [
        .init("L", "升", 1, "公升|liter|liters|litre|litres", "mL m³ gal fl oz"),
        .init("mL", "毫升", 0.001, "milliliter|milliliters|millilitre|millilitres", "L cm³ fl oz m³"),
        .init("m³", "立方米", 1000, "方|立方|cubicmeter|cubicmeters|cbm", "L ft³ mL cm³"),
        .init("cm³", "立方厘米", 0.001, "cc|立方公分", "mL L m³"),
        .init("gal", "美制加仑", 3.785411784, "加仑|gallon|gallons|usgal|美加仑", "L mL m³"),
        .init(
          "fl oz", "美制液盎司", 0.0295735295625, "液盎司|液体盎司|fluidounce|fluidounces|usfloz", "mL L cm³"),
        .init("ft³", "立方英尺", 28.316846592, "cuft|cubicfeet", "m³ L cm³"),
        .init("imp gal", "英制加仑", 4.54609, "英加仑", "L mL gal"),
        .init("mm³", "立方毫米", 1e-6, "", "cm³ mL L"),
        .init("μL", "微升", 1e-6, "ul", "mL L"),
      ]),
    Family(
      "速度",
      [
        .init(
          "km/h", "千米/小时", 1.0 / 3.6, "公里/小时|公里/时|千米/时|公里每小时|千米每小时|公里每时|kmh|kph|kmph|公里/钟头",
          "m/s mph kn"),
        .init("m/s", "米/秒", 1, "米每秒|mps|米/每秒", "km/h mph kn"),
        .init("mph", "英里/小时", 0.44704, "mi/h|英里每小时|英里/时|迈", "km/h m/s kn"),
        .init("kn", "节", 1852.0 / 3600, "kt|kts|knot|knots|海里每小时|海里/小时"),
        .init("ft/s", "英尺/秒", 0.3048, "英尺每秒"),
        .init("km/s", "千米/秒", 1000, "公里/秒|千米每秒|公里每秒", "m/s km/h mph"),
      ]),
    Family(
      "时间",
      [
        .init("h", "小时", 3600, "时|钟头|hr|hrs|hour|hours", "min s 天 周"),
        .init("min", "分钟", 60, "分|mins|minute|minutes", "h s 天 ms"),
        .init("s", "秒", 1, "秒钟|sec|secs|second|seconds", "min h ms 天"),
        .init("天", "日", 86400, "d|day|days", "h min 周 s"),
        .init("周", "星期", 604800, "礼拜|week|weeks|wk", "天 h min s"),
        .init("ms", "毫秒", 0.001, "millisecond|milliseconds", "s μs min h"),
        .init("μs", "微秒", 1e-6, "us|microsecond|microseconds", "ms s min"),
      ]),
    Family(
      "功率",
      [
        .init("kW", "千瓦", 1000, "kilowatt|kilowatts", "PS hp W MW"),
        .init("PS", "公制马力", 735.49875, "马力|匹|匹马力|公马力", "kW hp W"),
        .init("hp", "英制马力", 745.6998715822702, "机械马力|英马力|horsepower|bhp", "kW PS W"),
        .init("W", "瓦特", 1, "瓦|watt|watts", "kW PS hp"),
        .init("mW", "毫瓦", 0.001, "milliwatt|milliwatts", "W kW"),
        .init("MW", "兆瓦", 1e6, "megawatt|megawatts", "kW W PS"),
      ]),
    Family(
      "能量",
      [
        .init("kWh", "千瓦时", 3.6e6, "度电|千瓦小时|kw·h|千瓦·时", "Wh MJ kJ kcal"),
        .init("Wh", "瓦时", 3600, "瓦特小时|瓦小时|w·h", "kWh kJ J"),
        .init("kcal", "千卡", 4184, "大卡|千卡路里|kilocalorie|kilocalories", "kJ J cal"),
        .init("kJ", "千焦", 1000, "千焦耳|kilojoule|kilojoules", "kcal J cal Wh"),
        .init("J", "焦耳", 1, "焦|joule|joules", "kJ cal Wh"),
        .init("mJ", "毫焦", 0.001, "毫焦耳", "J kJ"),
        .init("MJ", "兆焦", 1e6, "兆焦耳", "kWh kJ kcal"),
        .init("cal", "卡路里", 4.184, "卡|小卡|calorie|calories", "J kcal kJ"),
      ]),
    Family(
      "压力",
      [
        .init("bar", "巴", 1e5, "巴压", "kPa psi MPa Pa"),
        .init("kPa", "千帕", 1000, "千帕斯卡", "bar psi MPa Pa"),
        .init("psi", "磅/平方英寸", 6894.757293168, "磅每平方英寸", "bar kPa MPa Pa"),
        .init("mPa", "毫帕", 0.001, "毫帕斯卡", "Pa kPa"),
        .init("MPa", "兆帕", 1e6, "兆帕斯卡", "kPa bar psi Pa"),
        .init("Pa", "帕斯卡", 1, "帕", "kPa MPa bar psi"),
        .init("atm", "标准大气压", 101325, "大气压"),
        .init("hPa", "百帕", 100, "毫巴|mbar"),
      ]),
    Family(
      "扭矩",
      [
        .init("N·m", "牛·米", 1, "牛米|牛顿米|牛顿·米|n*m|n-m"),
        .init("lb·ft", "磅力·英尺", 1.3558179483314004, "磅英尺|磅尺|lb-ft|lbft|ftlb|ft-lb|ft·lb|lbf·ft"),
        .init("kgf·m", "千克力·米", 9.80665, "公斤力米|公斤米|kgfm|kgf-m"),
      ]),
    Family(
      "数据容量",
      [
        .init("MB", "兆字节", 1e6, "megabyte|megabytes", "GB MiB KB Mb B"),
        .init("GB", "吉字节", 1e9, "gigabyte|gigabytes", "MB GiB TB Mb B"),
        .init("KB", "千字节", 1000, "kilobyte|kilobytes", "B MB KiB"),
        .init("TB", "太字节", 1e12, "terabyte|terabytes", "GB TiB MB"),
        .init("B", "字节", 1, "byte|bytes", "bit KB KiB MB"),
        .init("bit", "比特", 0.125, "位|bits", "B KB MB"),
        .init("Kb", "千比特", 125, "kilobit|kilobits|kbit", "KB bit B"),
        .init("Mb", "兆比特", 125000, "megabit|megabits|mbit", "MB KB bit"),
        .init("Gb", "吉比特", 125_000_000, "gigabit|gigabits|gbit", "GB MB bit"),
        .init("KiB", "二进制千字节", 1024, "", "B MiB KB"),
        .init("MiB", "二进制兆字节", 1_048_576, "", "KiB GiB MB"),
        .init("GiB", "二进制吉字节", 1_073_741_824, "", "MiB TiB GB"),
        .init("TiB", "二进制太字节", 1_099_511_627_776, "", "GiB MiB TB"),
      ]),
  ]
  struct Entry {
    let family: Family
    let unit: Measure
  }
  static func normalize(_ str: String) -> String {
    str.precomposedStringWithCompatibilityMapping
      .replacingOccurrences(of: "−", with: "-")
      .replacingOccurrences(of: "^2", with: "2")
      .replacingOccurrences(of: "^3", with: "3")
      .trimmingCharacters(in: .whitespacesAndNewlines)
  }
  static func key(_ input: String) -> String {
    let word = normalize(input).filter { !$0.isWhitespace }
    switch word {
    case "Nm", "NM": return "n·m"
    case "b": return "bit"
    case "Kb", "kb": return "kbit"
    case "Mb": return "mbit"
    case "Gb": return "gbit"
    case "mW": return "毫瓦"
    case "mJ": return "毫焦"
    case "mPa": return "毫帕"
    case "Cal": return "kcal"
    default: return word.lowercased()
    }
  }
  static let index: [String: Entry] = {
    var result = [String: Entry]()
    for f in families {
      for u in f.units {
        for alias in u.aliases {
          let k = key(alias)
          precondition(
            result[k] == nil || result[k]!.unit.symbol == u.symbol, "Ambiguous alias: " + k)
          result[k] = Entry(family: f, unit: u)
        }
      }
    }
    return result
  }()
  static let number = try! NSRegularExpression(
    pattern:
      #"^([+-]?(?:(?:[0-9]{1,3}(?:,[0-9]{3})+|[0-9]+)(?:\.[0-9]*)?|\.[0-9]+)(?:[eE][+-]?[0-9]+)?)\s*(.*)$"#
  )
  static let separator = try! NSRegularExpression(
    pattern: #"(?i)\s+to\s+|换算成|换算为|换成|转换为|转换成|转成|转为|等于多少|是多少|等于|多少|转|→|->|="#)
  static func format(_ n: Double) -> String {
    if n == 0 { return "0" }
    if abs(n) < 1e-7 || abs(n) >= 1e13 { return String(format: "%.10g", n) }
    let places = max(0, 7 - Int(floor(log10(abs(n)))))
    var s = String(format: "%.*f", places, n)
    if s.contains(".") {
      while s.last == "0" { s.removeLast() }
      if s.last == "." { s.removeLast() }
    }
    return s
  }
  static func parse(_ text: String) -> Conversion? {
    guard text.utf16.count <= 200 else { return nil }
    let str = normalize(text) as NSString
    guard
      let m = number.firstMatch(in: str as String, range: NSRange(location: 0, length: str.length)),
      var value = Double(
        str.substring(with: m.range(at: 1)).replacingOccurrences(of: ",", with: ""))
    else { return nil }
    let numeric = str.substring(with: m.range(at: 1))
    if value == 0,
      numeric.lowercased().prefix(while: { $0 != "e" }).contains(where: { "123456789".contains($0) }
      )
    {
      return Conversion("数值超出换算范围")
    }
    let rest =
      str.substring(with: m.range(at: 2)).trimmingCharacters(in: CharacterSet(charactersIn: "?？ "))
      as NSString
    if rest.length == 0 { return Conversion("在数字后输入单位，例如 5 公里、150 lb 或 72°F") }
    var source = rest as String
    var target: String?
    if let sep = separator.firstMatch(in: source, range: NSRange(location: 0, length: rest.length))
    {
      source = rest.substring(to: sep.range.location)
      target = rest.substring(from: NSMaxRange(sep.range))
    }
    let scale: [Character: Double] = ["万": 1e4, "亿": 1e8]
    var display = numeric
    if let prefix = source.first, let mul = scale[prefix] {
      display.append(prefix)
      source = String(source.dropFirst())
      value *= mul
    }
    guard let from = index[key(source)] else {
      if source.first == "," || source.first == "." {
        return Conversion("请检查数字格式，例如 1,500 米或 1.5 公里")
      }
      return nil
    }
    let unit = from.unit
    let group = from.family
    let base = (value - unit.offset) * unit.factor
    guard base.isFinite, value == 0 || unit.offset != 0 || base != 0 else {
      return Conversion("数值超出换算范围")
    }
    if group.name == "温度" && base < -273.1500000001 { return Conversion("温度不能低于绝对零度（−273.15 °C）") }
    var choices = [Measure]()
    if let target = target, !key(target).isEmpty {
      guard let to = index[key(target)] else { return Conversion("未识别目标单位，请试试「5 公里转英里」") }
      guard to.family.name == group.name else {
        return Conversion(group.name + "和" + to.family.name + "无法直接换算，请使用同类单位")
      }
      choices = [to.unit]
    } else {
      for sym in unit.preferred {
        if let dest = group.units.first(where: { $0.symbol == sym }) { choices.append(dest) }
      }
      for dest in group.units
      where dest.symbol != unit.symbol && !unit.preferred.contains(dest.symbol) {
        choices.append(dest)
      }
    }
    let rows = choices.compactMap { dest -> Conversion.Row? in
      var result = base / dest.factor + dest.offset
      if dest.symbol == unit.symbol { result = value }
      if group.name == "温度", abs(result) < 1e-12, unit.offset != 0 || dest.offset != 0 {
        result = 0
      }
      guard result.isFinite, result != 0 || base == 0 || dest.offset != 0 else { return nil }
      return Conversion.Row(number: format(result), unit: dest)
    }
    if rows.isEmpty { return Conversion("数值超出换算范围") }
    return Conversion(group.name + "换算   ·   " + display + " " + unit.name, rows)
  }
}
