# frozen_string_literal: true

Gem::Specification.new do |s|
  s.name = 'renewal-window-report'
  s.version = '1.0.0'
  s.summary = 'Group accounts by days until renewal and show the ARR in each window'
  s.description = 'Ruby CLI and library: from a CSV of accounts with ARR and renewal date, bucket them as overdue, 0-30, 31-60, 61-90 or 91+ days to renewal, show accounts, ARR and share of total ARR per bucket, and list what renews within 30 days. Offline.'
  s.authors = ['OneGTMLab']
  s.homepage = 'https://www.onegtmlab.dev/glossary/b2b-saas'
  s.license = 'MIT'
  s.required_ruby_version = '>= 2.7'
  s.files = Dir['lib/**/*.rb', 'bin/*', 'README.md', 'LICENSE']
  s.bindir = 'bin'
  s.executables = ['renewal-window-report']
  s.add_dependency 'csv'
  s.metadata = {
    'homepage_uri' => 'https://www.onegtmlab.dev/glossary/b2b-saas',
    'source_code_uri' => 'https://github.com/jaizendra-netizen/renewal-window-report',
    'documentation_uri' => 'https://www.onegtmlab.dev/glossary/b2b-saas'
  }
end
