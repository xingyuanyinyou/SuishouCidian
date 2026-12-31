import Foundation

let examples: [(String, Double)] = [
  ("1kg转斤", 2), ("5 公里", 5000), ("150 磅转公斤", 68.0388555), ("72°F", 22.22222222222), ("−４０℃", -40),
  ("1英里", 1.609344), ("12 in to cm", 30.48), ("5英尺", 1.524), ("1斤转克", 500), ("0°C", 32),
  ("0 K", -273.15), ("1000 mL", 1), ("2.5升", 2500), ("500毫升转升", 0.5), ("２．５公斤", 5),
  ("1m²转平方厘米", 10000), ("1立方米转升", 1000), ("1亩转平方米", 2000.0 / 3), ("1公里/小时转m/s", 1 / 3.6),
  ("60 mph", 96.56064), ("1.5小时", 90), ("90分钟", 1.5), ("1,000米转公里", 1), ("1万米转千米", 10),
  ("1GB转MB", 1000), ("1GiB转MiB", 1024), ("1Mb转MB", 0.125), ("2.5bar转kPa", 250), ("1度电转kJ", 3600),
  ("1马力转W", 735.49875), ("2Nm转牛米", 2), ("1nm转米", 1e-9), ("1.5e3m转km", 1.5), ("32°F", 0),
  ("1吨转kg", 1000), ("1.8m转cm", 180), ("1.5 小时转分", 90), ("1市斤转两", 10),
]
for (s, x) in examples {
  guard let result = Converter.parse(s)?.rows.first, let v = Double(result.number),
    abs(v - x) <= max(1e-13, abs(x) * 1e-7)
  else { fatalError("bad value " + s) }
}
for q in ["hello", "词典", "apple", "km", "海阔天空", "设计", "2026款"] {
  precondition(Converter.parse(q) == nil, q)
}
for q in ["1斤转米", "-1K", "-500摄氏度", "1e309 kg", "1e-324kg", "1.2.3米", "1kW转火星", "5"] {
  precondition(Converter.parse(q)?.rows.isEmpty == true, q)
}
var count = 0
for f in Converter.families {
  for u in f.units {
    for a in u.aliases {
      guard let c = Converter.parse("123 " + a), c.rows.count == f.units.count - 1,
        Set(c.rows.map { $0.unit.symbol }).count == c.rows.count,
        !c.rows.contains(where: { $0.unit.symbol == u.symbol })
      else { fatalError("Alias " + a) }
      count += 1
    }
  }
}
print(
  "Passed", examples.count, "conversions, 15 negative and dictionary cases,", count,
  "alias checks,", Converter.families.count, "categories,",
  Converter.families.map { $0.units.count }.reduce(0, +), "units")
let math = [
  "(128 + 72) × 85%": "170", "0.1 + 0.2 - 0.3": "0", "2^3^2": "512", "6÷(1+2)": "2", "−3^2": "-9",
  "(-3)^2": "9", "2^-3": "0.125", "32*1.25+1": "41", "100*20%": "20", "=12": "12", "2*3+4*5": "26",
  "(1+2)*3": "9", "0.25^0.5": "0.5", "1.2+3.4": "4.6", "1/4": "0.25", "2+2=": "4", "2×（3+4）": "14",
]
for (q, y) in math { precondition(Calculator.parse(q)?.rows.first?.value == y, q) }
for q in ["0/0", "(2+3", "1.2.3+4", "3(4)", "2^", "2 3+1", "(-1)^0.5", "1/0", "0^-2"] {
  precondition(Calculator.parse(q)?.rows.isEmpty == true, q)
}
for q in ["-2kg", "5cm", "abc", "5 km/h", "150 磅转公斤", "中文", "-20", "2m^2", "20°C"] {
  precondition(Calculator.parse(q) == nil, q)
}
let data = try Data(contentsOf: URL(fileURLWithPath: "Resources/eurofxref-daily.xml"))
guard let rates = Rates(data) else { fatalError("ECB XML") }
for q in [
  "100美元转人民币", "100 USD to CNY", "$100转人民币", "＄１００", "100 美金", "100 USD", "$100 to CNY",
  "100美元等于多少人民币",
] {
  let result = Rates.parse(q, table: rates)?.rows.first
  precondition(
    result?.unit.symbol == "CNY"
      && result?.number
        == String(format: "%.2f", 100 * rates.quotes["CNY"]! / rates.quotes["USD"]!),
    q)
}
for code in rates.quotes.keys {
  let c = Rates.parse("1 " + code, table: rates)
  precondition(c?.rows.count == rates.quotes.count - 1, code)
}
for q in ["1kg", "3km/h", "28m", "apple", "2^3", "5斤", "1m²", "1.5升", "1MPa"] {
  precondition(Rates.parse(q, table: rates) == nil, q)
}
precondition(Rates(Data("not XML".utf8)) == nil)
precondition(Rates.parse("2美元", table: nil)?.rows.isEmpty == true)
print(
  "Passed calculator, currency aliases, invalid data, offline fallback and", rates.quotes.count,
  "currencies")
