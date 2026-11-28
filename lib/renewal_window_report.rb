# frozen_string_literal: true

require 'csv'
require 'date'

# Group accounts by how many days remain until renewal and show the ARR in each window.
module RenewalWindowReport
  BUCKETS = ['overdue', '0-30', '31-60', '61-90', '91+'].freeze
  Account = Struct.new(:account, :arr, :renewal, :days, keyword_init: true)

  def self.bucket(days)
    return 'overdue' if days.negative?
    return '0-30' if days <= 30
    return '31-60' if days <= 60
    return '61-90' if days <= 90

    '91+'
  end

  def self.parse_date(text, line)
    s = text.to_s.strip
    raise ArgumentError, "line #{line}: bad renewal_date #{s.inspect}, expected yyyy-mm-dd" unless s.match?(/\A\d{4}-\d{2}-\d{2}\z/)

    Date.strptime(s, '%Y-%m-%d')
  rescue Date::Error
    raise ArgumentError, "line #{line}: bad renewal_date #{s.inspect}, not a real date"
  end

  def self.parse_arr(text, line)
    s = text.to_s.strip
    raise ArgumentError, "line #{line}: negative ARR #{s.inspect}" if s.match?(/\A-\d/)
    raise ArgumentError, "line #{line}: bad ARR #{s.inspect}, expected a number" unless s.match?(/\A\d+(\.\d+)?\z/)

    Rational(s)
  end

  def self.from_csv(text, today)
    table = CSV.parse(text, headers: true)
    missing = %w[account arr renewal_date] - (table.headers.compact.map(&:strip))
    raise ArgumentError, "missing column(s): #{missing.join(', ')}" unless missing.empty?
    raise ArgumentError, 'no rows in the CSV' if table.empty?

    table.each_with_index.map do |r, i|
      line = i + 2
      name = r['account'].to_s.strip
      raise ArgumentError, "line #{line}: empty account" if name.empty?

      renewal = parse_date(r['renewal_date'], line)
      Account.new(account: name, arr: parse_arr(r['arr'], line), renewal: renewal, days: (renewal - today).to_i)
    end
  end

  # Returns { bucket => { accounts:, arr:, share: } } in bucket order; share is a percentage of total ARR.
  def self.summarize(accounts)
    total = accounts.sum(Rational(0), &:arr)
    BUCKETS.to_h do |b|
      list = accounts.select { |a| bucket(a.days) == b }
      arr = list.sum(Rational(0), &:arr)
      share = total.zero? ? 0.0 : (arr / total * 100).to_f
      [b, { accounts: list.size, arr: arr, share: share }]
    end
  end

  def self.soon(accounts)
    accounts.select { |a| a.days >= 0 && a.days <= 30 }.sort_by { |a| [a.days, a.account] }
  end

  def self.money(value)
    whole = value.denominator == 1
    s = whole ? value.to_i.to_s : format('%.2f', value.to_f)
    int, frac = s.split('.')
    int = int.reverse.scan(/\d{1,3}/).join(',').reverse
    frac ? "#{int}.#{frac}" : int
  end

  def self.render(accounts)
    out = +format("%-9s %8s %13s %10s\n", 'window', 'accounts', 'ARR', 'share')
    summarize(accounts).each do |b, s|
      out << format("%-9s %8d %13s %9.1f%%\n", b, s[:accounts], money(s[:arr]), s[:share])
    end
    total = accounts.sum(Rational(0), &:arr)
    out << format("%-9s %8d %13s\n", 'total', accounts.size, money(total))
    out << "\nRenewing within 30 days, soonest first:\n"
    list = soon(accounts)
    if list.empty?
      out << "none\n"
    else
      out << format("%-18s %5s %10s\n", 'account', 'days', 'ARR')
      list.each { |a| out << format("%-18s %5d %10s\n", a.account, a.days, money(a.arr)) }
    end
    out
  end
end
