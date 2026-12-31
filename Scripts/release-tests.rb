#!/usr/bin/env ruby
# Run from repository root: ruby Scripts/release-tests.rb [--staged]
# Before committing, --staged binds reports to the tree. Default binds to HEAD.
require 'open3'
require 'fileutils'
require 'time'
require 'shellwords'

def capture!(*args)
  output, status = Open3.capture2(*args)
  abort "Failed: #{args.shelljoin}" unless status.success?
  output.strip
end

def revision
  abort 'Unstaged or untracked files' unless capture!('git', 'diff', '--name-only').empty? &&
    capture!('git', 'ls-files', '--others', '--exclude-standard').empty?
  return capture!('git', 'write-tree') if ARGV == ['--staged']
  abort 'Staged changes' unless capture!('git', 'diff', '--cached', '--name-only').empty?
  capture!('git', 'rev-parse', 'HEAD')
end

abort 'Expected [--staged]' unless ARGV.empty? || ARGV == ['--staged']
sha = revision
directory = "test_output/#{sha}/#{Time.now.utc.strftime('%Y%m%dT%H%M%SZ')}"
FileUtils.mkdir_p(directory)
puts directory
$stdout.sync = true

# Classify every discovered XCTest class. The security run deliberately repeats
# cross-cutting input-validation cases in addition to its dedicated tests.
suites = {
  'Unit' => %w[ContentFindHighlighterTests ContentLineSynchronizerTests DocumentTranslationStateTests
               FindMatchingTests FindStateTests LaTeXPreviewTests LineNumberPropertyTests LineNumberTextViewTests
               SourceFindHighlightTests TableColumnWidthsTests SettingsTests SearchTests LineEndingNormalizationTests
               MarkdownBlockParserTests MarkdownCoreTests ProgrammingLanguageTests SyntaxHighlighterTests SyntaxThemeTests],
  'Functional' => %w[FunctionalTests SearchFunctionalTests CoordinatorFunctionalTests SettingsFunctionalTests],
  'Integration' => %w[AccessibilityTests DocumentViewerTests TableIntegrationTests],
  'Security' => %w[FileAccessTests TableSecurityTests]
}
inventory = capture!('swift', 'test', 'list').lines.map(&:strip).reject(&:empty?)
abort 'Unexpected test identifier' unless inventory.all? { |id| id.match?(/\A\w+\.\w+\/test\w+\z/) }
classes = inventory.map { |id| id.split(/[.\/]/)[1] }.uniq
missing = (classes - suites.values.flatten) + (suites.values.flatten - classes)
abort "Unmapped or missing test classes: #{missing}" unless missing.empty?

failed = []
suites.each do |suite, names|
  filter = "\\.(#{names.join('|')})/"
  filter += '|/test(SecurityValidation|InvalidRegexFailsClosed|InvalidRegexReportsInvalidWithoutMutating|LocalImageBoundary|RejectedSavePreservesFileAndAllowsRetry)$' if suite == 'Security'
  expected = inventory.grep(Regexp.new(filter)).sort
  command = ['swift', 'test', '--skip-build', '--filter', filter]
  log, status = Open3.capture2e(*command)
  File.write("#{directory}/#{suite}.log", log)
  results = log.scan(/^Test Case '-\[(\w+\.\w+) (test\w+)\]' (passed|failed|skipped) /)
  passed = results.select { |_, _, result| result == 'passed' }.map { |klass, method, _| "#{klass}/#{method}" }.sort
  ok = status.success? && !expected.empty? && expected == passed && passed.length == results.length && revision == sha
  report = [
    "suite: #{suite}", "candidate #{ARGV.empty? ? 'commit' : 'tree'} SHA: #{sha}",
    "timestamp: #{Time.now.utc.iso8601}", "command: #{command.shelljoin}",
    "exit: #{status.exitstatus || status.inspect}", "count: #{results.length}", "expected: #{expected.length}",
    "passed: #{passed.length}", "not passed: #{(expected - passed).join(', ')}", "result: #{ok ? 'PASS' : 'FAIL'}"
  ]
  File.write("#{directory}/#{suite}.txt", report.join("\n") + "\n")
  puts "#{suite}: #{passed.length}/#{expected.length} #{report.last}"
  failed << suite unless ok
end
abort "Failed: #{failed.join(', ')}" unless failed.empty? && revision == sha
