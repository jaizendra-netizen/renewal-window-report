# renewal-window-report

Ruby command line tool and library. Give it a CSV of accounts with ARR and renewal date and it sorts them into windows by days until renewal: overdue (date already passed), 0-30, 31-60, 61-90 and 91 or more. For each window it shows the number of accounts, the ARR and the share of total ARR, then lists the accounts renewing within 30 days, soonest first.

Part of the [OneGTMLab](https://www.onegtmlab.dev) free GTM tools. Background on the idea: [B2B SaaS](https://www.onegtmlab.dev/glossary/b2b-saas).

## Install

```
gem install renewal-window-report
```

## Use

CSV columns: account, arr, renewal_date (yyyy-mm-dd). Days are counted from today, or from the date you pass with --today (the example below passes a fixed date so the output is repeatable). A renewal dated today is 0 days and sits in 0-30. A bad date or a negative ARR stops the run with an error and a non-zero exit code.

```
$ ruby bin/renewal-window-report sample.csv --today 2026-11-28
window    accounts           ARR      share
overdue          1       120,000      17.4%
0-30             3       150,000      21.7%
31-60            3       130,000      18.8%
61-90            1        50,000       7.2%
91+              2       240,000      34.8%
total           10       690,000

Renewing within 30 days, soonest first:
account             days        ARR
Pied Piper             5     25,000
Acme Robotics         12     45,000
Globex                30     80,000
```

## Test

```
ruby test/run.rb
```

Offline, no network calls, no dependencies beyond the language runtime. MIT licensed.
