# frozen_string_literal: true

require 'open3'
require_relative '../lib/renewal_window_report'

$failures = 0
$count = 0

def check(name, expected, actual)
  $count += 1
  return if expected == actual

  $failures += 1
  warn "FAIL #{name}: expected #{expected.inspect}, got #{actual.inspect}"
end

def raises(name, pattern)
  $count += 1
  yield
  $failures += 1
  warn "FAIL #{name}: no error raised"
rescue ArgumentError => e
  return if e.message.match?(pattern)

  $failures += 1
  warn "FAIL #{name}: message #{e.message.inspect} does not match #{pattern.inspect}"
end

R = RenewalWindowReport
TODAY = Date.new(2026, 11, 28)
ROOT = File.expand_path('..', __dir__)

# Bucket edges: -1 overdue, 0 and 30 in 0-30, 31 and 60 in 31-60, 61 and 90 in 61-90, 91 in 91+.
check('edge -1', 'overdue', R.bucket(-1))
check('edge 0', '0-30', R.bucket(0))
check('edge 30', '0-30', R.bucket(30))
check('edge 31', '31-60', R.bucket(31))
check('edge 60', '31-60', R.bucket(60))
check('edge 61', '61-90', R.bucket(61))
check('edge 90', '61-90', R.bucket(90))
check('edge 91', '91+', R.bucket(91))

# Days from the sample, counted by hand from 2026-11-28.
# Nov 20 = -8; Dec 3 = 5; Dec 10 = 12; Dec 28 = 30; Dec 29 = 31; Jan 20 = 53; Jan 27 = 60; Feb 26 = 90; Feb 27 = 91.
accounts = R.from_csv(File.read(File.join(ROOT, 'sample.csv')), TODAY)
days = accounts.to_h { |a| [a.account, a.days] }
check('days Northwind', -8, days['Northwind'])
check('days Pied Piper', 5, days['Pied Piper'])
check('days Acme Robotics', 12, days['Acme Robotics'])
check('days Globex', 30, days['Globex'])
check('days Initech', 31, days['Initech'])
check('days Umbrella', 53, days['Umbrella'])
check('days Soylent', 60, days['Soylent'])
check('days Hooli', 90, days['Hooli'])
check('days Stark', 91, days['Stark'])

# Total ARR 690,000. Overdue 120,000 (17.4%), 0-30 150,000 (21.7%), 31-60 130,000 (18.8%),
# 61-90 50,000 (7.2%), 91+ 240,000 (34.8%).
sum = R.summarize(accounts)
check('overdue accounts', 1, sum['overdue'][:accounts])
check('0-30 accounts', 3, sum['0-30'][:accounts])
check('31-60 accounts', 3, sum['31-60'][:accounts])
check('61-90 accounts', 1, sum['61-90'][:accounts])
check('91+ accounts', 2, sum['91+'][:accounts])
check('overdue arr', 120_000, sum['overdue'][:arr])
check('0-30 arr', 150_000, sum['0-30'][:arr])
check('31-60 arr', 130_000, sum['31-60'][:arr])
check('61-90 arr', 50_000, sum['61-90'][:arr])
check('91+ arr', 240_000, sum['91+'][:arr])
check('total arr', 690_000, sum.values.sum(Rational(0)) { |s| s[:arr] })
check('share overdue', 17.4, sum['overdue'][:share].round(1))
check('share 0-30', 21.7, sum['0-30'][:share].round(1))
check('share 31-60', 18.8, sum['31-60'][:share].round(1))
check('share 61-90', 7.2, sum['61-90'][:share].round(1))
check('share 91+', 34.8, sum['91+'][:share].round(1))

# Within 30 days, soonest first: Pied Piper 5, Acme Robotics 12, Globex 30. Overdue is not listed.
check('soon order', ['Pied Piper', 'Acme Robotics', 'Globex'], R.soon(accounts).map(&:account))
check('soon days', [5, 12, 30], R.soon(accounts).map(&:days))

out = R.render(accounts)
check('render has total row', true, out.include?('690,000'))
check('render has share', true, out.include?('34.8%'))

# Same file, a later date: on 2026-12-28 Globex renews today (0 days) and Northwind is 38 days overdue.
later = R.from_csv(File.read(File.join(ROOT, 'sample.csv')), Date.new(2026, 12, 28))
check('later Globex days', 0, later.find { |a| a.account == 'Globex' }.days)
check('later Northwind days', -38, later.find { |a| a.account == 'Northwind' }.days)

# Decimal ARR is exact: 100.10 + 200.20 = 300.30.
dec = R.from_csv("account,arr,renewal_date\nA,100.10,2026-12-01\nB,200.20,2026-12-02\n", TODAY)
check('decimal sum', Rational('300.30'), R.summarize(dec)['0-30'][:arr])
check('money decimal', '300.30', R.money(Rational('300.30')))
check('money whole', '1,234,567', R.money(Rational(1_234_567)))

# Errors.
raises('bad calendar date', /line 2.*not a real date/) { R.from_csv("account,arr,renewal_date\nA,10,2026-02-30\n", TODAY) }
raises('bad date format', /line 2.*bad renewal_date/) { R.from_csv("account,arr,renewal_date\nA,10,12/01/2026\n", TODAY) }
raises('negative arr', /line 3.*negative ARR/) { R.from_csv("account,arr,renewal_date\nA,10,2026-12-01\nB,-5,2026-12-02\n", TODAY) }
raises('non-numeric arr', /bad ARR/) { R.from_csv("account,arr,renewal_date\nA,ten,2026-12-01\n", TODAY) }
raises('missing column', /missing column/) { R.from_csv("account,arr\nA,10\n", TODAY) }
raises('no rows', /no rows/) { R.from_csv("account,arr,renewal_date\n", TODAY) }

# Command line: exit code and message.
_o, e, st = Open3.capture3(File.join(ROOT, 'bin/renewal-window-report'), File.join(ROOT, 'sample.csv'), '--today', '2026-13-01')
check('cli bad --today exit', false, st.success?)
check('cli bad --today message', true, e.start_with?('error:'))
o, _e, st = Open3.capture3(File.join(ROOT, 'bin/renewal-window-report'), File.join(ROOT, 'sample.csv'), '--today', '2026-11-28')
check('cli ok exit', true, st.success?)
check('cli output matches render', R.render(accounts), o)

puts "#{$count - $failures} of #{$count} checks passed"
exit($failures.zero? ? 0 : 1)
