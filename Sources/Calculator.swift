import Foundation

/// Small, bounded expression parser. No script engine or dynamic evaluation.
struct Calculator {
  enum Problem: Error { case invalid, zero, overflow }
  private let chars: [Character]
  private var i = 0
  private var current: Character? { i < chars.count ? chars[i] : nil }
  private mutating func take(_ ch: Character) -> Bool {
    if current == ch {
      i += 1
      return true
    }
    return false
  }
  private mutating func sum() throws -> Decimal {
    var x = try product()
    while true {
      if take("+") { x += try product() } else if take("-") { x -= try product() } else { return x }
      guard !x.isNaN else { throw Problem.overflow }
    }
  }
  private mutating func product() throws -> Decimal {
    var x = try signed()
    while true {
      if take("*") {
        x *= try signed()
      } else if take("/") {
        let y = try signed()
        guard y != 0 else { throw Problem.zero }
        x /= y
      } else {
        return x
      }
      guard !x.isNaN else { throw Problem.overflow }
    }
  }
  private mutating func signed() throws -> Decimal {
    if take("-") { return try -signed() }
    if take("+") { return try signed() }
    var x: Decimal
    if take("(") {
      x = try sum()
      guard take(")") else { throw Problem.invalid }
    } else {
      let start = i
      while let c = current, c.isNumber || c == "." { i += 1 }
      let literal = String(chars[start..<i])
      guard start < i, Double(literal) != nil else { throw Problem.invalid }
      guard literal.count <= 38,
        let v = Decimal(string: literal, locale: Locale(identifier: "en_US_POSIX"))
      else { throw Problem.overflow }
      x = v
    }
    if take("%") { x /= 100 }
    if take("^") {
      let y = try signed()
      if x == 0 && y < 0 { throw Problem.zero }
      if let exponent = Int(NSDecimalNumber(decimal: y).stringValue),
        (-100...100).contains(exponent)
      {
        var power = Decimal(1)
        for _ in 0..<abs(exponent) {
          power *= x
          guard !power.isNaN, x == 0 || power != 0 else { throw Problem.overflow }
        }
        x = exponent < 0 ? 1 / power : power
      } else {
        let real = pow(
          NSDecimalNumber(decimal: x).doubleValue, NSDecimalNumber(decimal: y).doubleValue)
        guard real.isFinite, abs(real) < 1e120, real == 0 || abs(real) > 1e-115 else {
          throw Problem.overflow
        }
        x = Decimal(real)
      }
    }
    guard !x.isNaN else { throw Problem.overflow }
    return x
  }
  static func parse(_ input: String) -> Conversion? {
    guard input.utf16.count <= 200 else { return nil }
    var s = input.precomposedStringWithCompatibilityMapping.replacingOccurrences(of: "−", with: "-")
      .replacingOccurrences(of: "×", with: "*").replacingOccurrences(of: "÷", with: "/")
      .trimmingCharacters(in: .whitespacesAndNewlines)
    guard s.contains(where: { $0.isNumber }),
      s.allSatisfy({ $0.isWhitespace || "0123456789.+-*/()^%=".contains($0) })
    else { return nil }
    let explicit = s.first == "=" || s.last == "="
    if s.first == "=" { s.removeFirst() }
    if s.last == "=" { s.removeLast() }
    let body = s.filter { !$0.isWhitespace }
    guard explicit || body.dropFirst().contains(where: { "+-*/^%()".contains($0) }) else {
      return nil
    }
    guard s.range(of: #"[0-9.]\s+[0-9.]"#, options: .regularExpression) == nil else {
      return Conversion("请在数字之间加上运算符")
    }
    do {
      var parser = Calculator(chars: Array(body))
      let v = try parser.sum()
      guard parser.current == nil else { throw Problem.invalid }
      let decimal = NSDecimalNumber(decimal: v)
      let answer =
        decimal.stringValue.count <= 20
        ? decimal.stringValue : String(format: "%.14g", decimal.doubleValue)
      return Conversion("计算结果", [.init(number: answer, unit: Measure("", "结果", 1))])
    } catch Problem.zero { return Conversion("除数不能为零") } catch Problem.overflow {
      return Conversion("计算超出实数范围")
    } catch { return Conversion("请检查算式和括号，例如 (128 + 72) × 0.85") }
  }
}
